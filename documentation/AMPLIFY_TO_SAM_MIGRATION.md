# Migración de Amplify Gen 1 a SAM

AWS avisó que Amplify Gen 1 (CLI + Studio) entra en mantenimiento el
2026-05-01 y deja de tener soporte el 2027-05-01. En vez de migrar a Gen 2,
saqueganador deja Amplify del todo y pasa a un stack de SAM (`saqueganador`,
[`template.yaml`](../template.yaml) en la raíz), igual que billy.

## Qué manejaba Amplify y adónde va

| Antes (Amplify) | Después (stack `saqueganador`) |
| --- | --- |
| User pool `us-east-1_1zv8qzlMB` (12 usuarios) + client web `g8cdtkkv398vqfq69lpsctssb`, en el stack `amplify-saqueganador-main-00336` | Los mismos recursos, **importados** (mismos ids, mismos usuarios y contraseñas). `DeletionPolicy: Retain` + `DeletionProtection: ACTIVE` |
| Amplify Hosting (app `dfskv3017xp77`), build con `amplifyPush --simple` que generaba `aws-exports.js` | S3 + CloudFront (OAC) + ACM + Route 53. Deploy con [`website/deploy.sh`](../website/deploy.sh) |
| Reglas de rewrite de Amplify (apex → www con 302, SPA fallback) | CloudFront Function `saqueganador-website-router` |
| `aws-exports.js` (generado, gitignoreado) | [`website/src/aws-config.ts`](../website/src/aws-config.ts), commiteado |

Nada de esto cambia:
- **Lambdas y tablas de DynamoDB**: ya estaban fuera de Amplify, se siguen
  deployando con `lambdas/deploy.sh`. El trigger `PostConfirmation` →
  `saqueganador-auth-bridge` queda declarado en el template, así un deploy no
  lo desengancha.
- **La librería cliente `aws-amplify`** (website v5, mobile v6) sigue
  soportada; solo se retira el CLI/backend.
- **Mobile** ya apuntaba al pool y client de prod de forma fija (`mobile/src/config/env.ts`).

> Nota: el `aws-exports.js` local apuntaba a un pool de dev
> (`us-east-1_fb4gWLh0d`) que ya no existe. Ahora `ng serve` en local usa el
> pool de prod, igual que mobile.

## Estado

**Completada el 2026-12-07.** Los pasos 0–6 se corrieron ese día. Amplify ya
no maneja nada en la cuenta. Lo que se encontró en el camino:

- **Paso 2 trabado 1 hora:** la Lambda del custom resource de Amplify
  (`UserPoolClientInputs`) estaba en `nodejs22.x` y hacía `require('aws-sdk')`,
  que ya no viene en ese runtime. Crasheaba sin responderle a CloudFormation,
  que esperó su timeout de 1 hora y marcó el delete como fallido. Se reemplazó
  el código por [`stub-cfn-success.js`](../infra/migration/stub-cfn-success.js),
  que solo responde SUCCESS, y el reintento borró el stack. En el paso 6 se
  puso el stub *antes* de borrar.
- **Paso 3:** un import de CloudFormation no acepta `--tags`. El primer
  `sam deploy` los agregó.
- **Paso 4:** las Function URLs solo aceptan CORS desde
  `www.saqueganador.com.ar` y `localhost:4200`, así que en el dominio
  `*.cloudfront.net` solo se probó el login. Las llamadas a la API se
  probaron después del corte.
- **Paso 6:** los stacks huérfanos de `develop` colgaban de un root stack,
  `amplify-saqueganador-develop-12116`, que se borró entero. También se borró
  el CNAME de validación del certificado viejo de Amplify (`_2b3d07ec…`) y se
  sacó `main.dfskv3017xp77.amplifyapp.com` del CORS de las 10 Function URLs.
- Los archivos locales de Amplify sin trackear (`amplify-backup-1`,
  `#current-cloud-backend`, `aws-exports.js`, etc.) quedaron en
  `../amplify-leftovers-backup/`, fuera del repo.

## Runbook (una sola vez)

Los scripts están en [`infra/migration/`](../infra/migration). Cada uno
muestra lo que va a hacer y pide confirmación antes de cada cambio en AWS.
Correrlos **en orden**:

| # | Paso | Corte del sitio |
| --- | --- | --- |
| 0 | `./infra/migration/00-disable-amplify-autobuild.sh`: apaga el auto-build de Amplify Hosting. **Antes de pushear este cambio a `main`**: si no, un build de Amplify podría correr `amplifyPush` contra el backend borrado y crear un pool nuevo vacío. | no |
| 1 | `./infra/migration/01-retain-user-pool.sh`: marca el pool y el client web con `DeletionPolicy: Retain` en el stack de Amplify. | no |
| 2 | `./infra/migration/02-delete-amplify-backend.sh`: borra el stack del backend de Amplify. El pool queda (el script verifica el paso 1 antes de borrar). | no |
| 3 | `./infra/migration/03-import-user-pool.sh`: crea el stack `saqueganador` importando el pool y el client. | no |
| 4 | `sam deploy --parameter-overrides EnableCustomDomain=false` y después `website/deploy.sh`: crea bucket, certificado y CloudFront **sin** el dominio. Probar el sitio en el dominio `*.cloudfront.net` (output `WebsiteCloudFrontDomain`): login, equipo, ranking. | no |
| 5 | `./infra/migration/05-cutover-domain.sh`: saca el dominio de Amplify, borra los registros DNS viejos y corre `sam deploy` con el dominio. | **sí, unos minutos** (un alias de CloudFront solo puede estar en una distribución) |
| 6 | `./infra/migration/06-cleanup-amplify.sh`: borra la app de Amplify Hosting, el bucket de deployment de Amplify y los stacks huérfanos del ambiente `develop` de 2023. Después, `git rm -r` de las carpetas `lambdas/amplify-saqueganador-*` y `lambdas/saqueganador98831f71*` (copias locales de funciones de esos stacks). | no |

Si algo falla entre los pasos 2 y 3, el pool sigue existiendo, solo que fuera
de cualquier stack, y el sitio sigue andando. Reintentar el paso 3.

El pool `amplify_backend_manager_d1yyie7duxfoar` (Amplify Studio de una app
que ya no existe, con solo el usuario `aws-amplify-admin`) se borró a mano el
2026-12-07.

## Después de la migración

```bash
sam deploy                 # infraestructura (pool, hosting); pide confirmar el changeset
website/deploy.sh          # build + subir el sitio + invalidar CloudFront
lambdas/deploy.sh <fn>     # lambdas, igual que antes
```

**Ojo con el user pool en `template.yaml`:** cambiar `UserPoolName`, `Schema`
o `UsernameAttributes` hace que CloudFormation lo **reemplace** (pool nuevo,
sin usuarios). `DeletionProtection` y `Retain` evitan que se borre el viejo,
pero igual el sitio quedaría apuntando a uno vacío. Revisar siempre el
changeset de `sam deploy` antes de confirmar.
