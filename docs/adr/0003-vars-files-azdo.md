# ADR-0003 · Reutilizar los vars-files de AzDO

- **Estado:** aceptada
- **Contexto:** decenas de repos tienen `devsecops/vars/vars-files-<env>.yaml`. Reescribirlos frena la migración.
- **Decisión:** el composite `load-vars` lee el formato AzDO (mapa y lista), normaliza como AzDO y falla rápido ante lo que GitHub no puede honrar (`group`, `template`, expresiones, macros, secretos). Traduce una lista blanca de variables predefinidas (`$(System.DefaultWorkingDirectory)`...).
- **Consecuencias:**
  - ✅ Migración por repo en minutos.
  - ✅ Errores claros con archivo y línea.
  - ⚠️ `appVarGroup` y `*ServiceConnection` quedan como deuda: se reemplazan por Environments y org secrets/OIDC.
