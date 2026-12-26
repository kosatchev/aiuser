# Working on AIUser

- Keep the executable named `aiuser`, its relative symlink `ai` and the default account `aiuser`.
- Treat configuration as data. Keep host and target account operations distinct.
- Preserve foreign commands, ACLs and user data. Exercise installer changes in the lifecycle fixture.
- Run `bash scripts/test.sh` after code changes. Check both launch names and keep the Russian and English quick starts aligned.
- Keep generated archives, machine configuration, credentials and migration reports out of commits.
