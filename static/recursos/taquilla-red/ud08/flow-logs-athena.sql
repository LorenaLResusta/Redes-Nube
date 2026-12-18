-- UD08 · Práctica 8.1: análisis de los registros de flujo de la VPC con Athena.
-- Sustituye NOMBRE_BUCKET e ID_CUENTA. Los registros se guardan en Parquet,
-- particionados por hora (formato por defecto de AWS, campos versión 2).

CREATE EXTERNAL TABLE IF NOT EXISTS flujos_taquilla (
  version int,
  account_id string,
  interface_id string,
  srcaddr string,
  dstaddr string,
  srcport int,
  dstport int,
  protocol bigint,
  packets bigint,
  bytes bigint,
  start bigint,
  `end` bigint,
  action string,
  log_status string
)
PARTITIONED BY (`aws-region` string, `year` string, `month` string, `day` string, `hour` string)
STORED AS PARQUET
LOCATION 's3://NOMBRE_BUCKET/AWSLogs/aws-account-id=ID_CUENTA/aws-service=vpcflowlogs/'
TBLPROPERTIES ('EXTERNAL'='true');

-- Carga las particiones nuevas (ejecútalo cada vez que quieras ver datos recientes)
MSCK REPAIR TABLE flujos_taquilla;

-- 1. Lo que se ha rechazado: ¿quién llama a la puerta?
SELECT srcaddr, dstport, protocol, count(*) AS intentos
FROM flujos_taquilla
WHERE action = 'REJECT'
GROUP BY srcaddr, dstport, protocol
ORDER BY intentos DESC
LIMIT 20;

-- 2. Los puertos más atacados desde fuera de la VPC
SELECT dstport, count(DISTINCT srcaddr) AS origenes, count(*) AS intentos
FROM flujos_taquilla
WHERE action = 'REJECT' AND NOT srcaddr LIKE '10.%'
GROUP BY dstport
ORDER BY origenes DESC
LIMIT 10;

-- 3. Quién habla más con quién dentro de la red (bytes)
SELECT srcaddr, dstaddr, dstport, sum(bytes) / 1048576 AS mib
FROM flujos_taquilla
WHERE action = 'ACCEPT' AND srcaddr LIKE '10.%' AND dstaddr LIKE '10.%'
GROUP BY srcaddr, dstaddr, dstport
ORDER BY mib DESC
LIMIT 20;

-- 4. ¿Alguien de la capa de datos ha intentado salir a Internet? (no debería)
SELECT srcaddr, dstaddr, dstport, action, from_unixtime(start) AS hora
FROM flujos_taquilla
WHERE srcaddr LIKE '10.20.2_.%' AND NOT dstaddr LIKE '10.%'
ORDER BY start DESC
LIMIT 50;

-- 5. Tráfico que pasa por la NAT (coste): bytes por servidor de aplicación
SELECT srcaddr, sum(bytes) / 1048576 AS mib_salida
FROM flujos_taquilla
WHERE srcaddr LIKE '10.20.1_.%' AND NOT dstaddr LIKE '10.%' AND action = 'ACCEPT'
GROUP BY srcaddr
ORDER BY mib_salida DESC;
