#!/usr/bin/env python3
"""UD08 · Práctica 8.3: auditoría automática de la red de TaquillaAlacant.

Revisa la cuenta del laboratorio y avisa de lo que incumple la política de red:
  - grupos de seguridad con puertos de administración abiertos a Internet,
  - grupos con todo el tráfico permitido desde Internet,
  - VPC sin registros de flujo,
  - IP elásticas sin asociar (cuestan dinero sin dar servicio),
  - subredes que asignan IP pública automáticamente,
  - ACL de red con reglas que permiten todo desde Internet.

Uso:   python3 auditar_red.py [--region us-east-1] [--json] [--etiqueta Proyecto=TaquillaAlacant]
Salida: código 0 si no hay hallazgos graves, 1 si los hay (útil en un pipeline de CI).
"""
import argparse
import json
import sys

import boto3
from botocore.exceptions import BotoCoreError, ClientError

PUERTOS_ADMIN = {22: "SSH", 3389: "RDP", 5432: "PostgreSQL", 3306: "MySQL", 6379: "Redis", 9100: "node exporter"}
INTERNET = {"0.0.0.0/0", "::/0"}


def hallazgo(gravedad, recurso, problema, solucion):
    return {"gravedad": gravedad, "recurso": recurso, "problema": problema, "solucion": solucion}


def nombre(etiquetas, por_defecto):
    for e in etiquetas or []:
        if e["Key"] == "Name":
            return e["Value"]
    return por_defecto


def filtros_etiqueta(etiqueta):
    if not etiqueta:
        return []
    clave, _, valor = etiqueta.partition("=")
    return [{"Name": f"tag:{clave}", "Values": [valor]}]


def revisar_grupos(ec2, filtros):
    res = []
    for pagina in ec2.get_paginator("describe_security_groups").paginate(Filters=filtros):
        for sg in pagina["SecurityGroups"]:
            ident = f"{sg['GroupId']} ({sg['GroupName']})"
            for regla in sg["IpPermissions"]:
                origenes = {r["CidrIp"] for r in regla.get("IpRanges", [])}
                origenes |= {r["CidrIpv6"] for r in regla.get("Ipv6Ranges", [])}
                if not origenes & INTERNET:
                    continue
                if regla["IpProtocol"] == "-1":
                    res.append(hallazgo("ALTA", ident, "Todo el tráfico permitido desde Internet",
                                        "Permite solo los puertos necesarios, desde el grupo de origen"))
                    continue
                desde, hasta = regla.get("FromPort", 0), regla.get("ToPort", 65535)
                for puerto, servicio in PUERTOS_ADMIN.items():
                    if desde <= puerto <= hasta:
                        res.append(hallazgo("ALTA", ident, f"{servicio} ({puerto}) abierto a Internet",
                                            "Usa Session Manager o limita el origen a un grupo de seguridad"))
                if hasta - desde > 100:
                    res.append(hallazgo("MEDIA", ident, f"Rango amplio de puertos {desde}-{hasta} abierto a Internet",
                                        "Abre solo los puertos que usa el servicio"))
    return res


def revisar_flow_logs(ec2, filtros):
    vpcs = {v["VpcId"]: nombre(v.get("Tags"), v["VpcId"])
            for v in ec2.describe_vpcs(Filters=filtros)["Vpcs"]}
    con_registro = {f["ResourceId"] for f in ec2.describe_flow_logs()["FlowLogs"]
                    if f.get("FlowLogStatus") == "ACTIVE"}
    return [hallazgo("ALTA", f"{vid} ({n})", "La VPC no tiene registros de flujo",
                     "Activa los registros de flujo hacia S3 o CloudWatch Logs")
            for vid, n in vpcs.items() if vid not in con_registro]


def revisar_ip_elasticas(ec2):
    return [hallazgo("MEDIA", d["PublicIp"], "IP elástica sin asociar (≈3,60 $ al mes sin uso)",
                     "Libérala si no la necesitas")
            for d in ec2.describe_addresses()["Addresses"] if "AssociationId" not in d]


def revisar_subredes(ec2, filtros):
    return [hallazgo("BAJA", f"{s['SubnetId']} ({nombre(s.get('Tags'), s['CidrBlock'])})",
                     "La subred asigna IP pública automáticamente a todo lo que se lanza",
                     "Desactiva MapPublicIpOnLaunch y pide la IP pública solo donde haga falta")
            for s in ec2.describe_subnets(Filters=filtros)["Subnets"] if s.get("MapPublicIpOnLaunch")]


def revisar_acl(ec2, filtros):
    res = []
    for acl in ec2.describe_network_acls(Filters=filtros)["NetworkAcls"]:
        if acl.get("IsDefault"):
            continue  # la ACL por defecto lo permite todo por diseño
        for e in acl["Entries"]:
            if (not e["Egress"] and e["RuleAction"] == "allow" and e["Protocol"] == "-1"
                    and e.get("CidrBlock") in INTERNET and e["RuleNumber"] < 32767):
                res.append(hallazgo("MEDIA", acl["NetworkAclId"],
                                    f"La regla {e['RuleNumber']} permite toda la entrada desde Internet",
                                    "Limita la ACL a los protocolos y rangos necesarios"))
    return res


def main():
    p = argparse.ArgumentParser(description="Auditoría de la red de TaquillaAlacant")
    p.add_argument("--region", default="us-east-1")
    p.add_argument("--json", action="store_true", help="salida en JSON (para otros programas)")
    p.add_argument("--etiqueta", default="", help="limita la revisión a una etiqueta, p. ej. Proyecto=TaquillaAlacant")
    args = p.parse_args()

    ec2 = boto3.client("ec2", region_name=args.region)
    filtros = filtros_etiqueta(args.etiqueta)
    try:
        hallazgos = (revisar_grupos(ec2, filtros) + revisar_flow_logs(ec2, filtros) + revisar_ip_elasticas(ec2)
                     + revisar_subredes(ec2, filtros) + revisar_acl(ec2, filtros))
    except (BotoCoreError, ClientError) as error:
        print(f"No se pudo consultar AWS: {error}", file=sys.stderr)
        return 2

    orden = {"ALTA": 0, "MEDIA": 1, "BAJA": 2}
    hallazgos.sort(key=lambda h: orden[h["gravedad"]])
    if args.json:
        print(json.dumps(hallazgos, ensure_ascii=False, indent=2))
    elif not hallazgos:
        print("Sin hallazgos: la red cumple la política revisada.")
    else:
        for h in hallazgos:
            print(f"[{h['gravedad']:5}] {h['recurso']}\n        {h['problema']}\n        → {h['solucion']}")
        print(f"\n{len(hallazgos)} hallazgos ({sum(h['gravedad'] == 'ALTA' for h in hallazgos)} graves).")
    return 1 if any(h["gravedad"] == "ALTA" for h in hallazgos) else 0


if __name__ == "__main__":
    sys.exit(main())
