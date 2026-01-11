# chatgpt-carand

Este repositorio contiene dos versiones del Expert Advisor para MetaTrader 4:

- **AutoHedgeEA.mq4**: versión original.
- **hedging codex 1.mq4**: copia directa pensada para compilar con el nombre solicitado en los comentarios de revisión.

El EA implementa la lógica solicitada para el robot "mara":
- Gestión de ciclos de órdenes BUY/SELL y cobertura con incremento de lotaje.
- Parámetros completos para rangos temporales, alertas, GPO, TSC, reinicio automático y programación horaria.
- Registro opcional en ficheros y alertas sonoras, email o push.

Puedes copiar cualquiera de los dos archivos (`AutoHedgeEA.mq4` o `hedging codex 1.mq4`) en la carpeta `MQL4/Experts` de tu MetaTrader 4 para compilarlo y utilizarlo.
