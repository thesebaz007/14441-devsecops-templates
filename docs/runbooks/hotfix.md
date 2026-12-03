# Runbook: hotfix

No hay atajo a prod: un hotfix es una release de patch.

1. `git switch -c release/vX.Y.(Z+1) main` (desde `main`, que es prod).
2. Commit del fix + PR a `main`.
3. Si hay otra release en curso, se forma en cola (un tren a la vez). Decide si la otra espera o se rechaza su aprobación de prod.
4. Aprueba prod, mergea, tag automático.
5. Actualiza las otras ramas de release desde `main` (el ruleset lo exige).
