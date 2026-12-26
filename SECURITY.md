# Security model

The main account controls the installer, settings, Weston and its shell. A separate Linux UID runs applications and owns the agent runtime. Only grant the agent access to files it needs. Keep it out of sudoers and sensitive groups. Run `aiuser doctor` after account, ACL or desktop changes.

The agent shares the host kernel, hardware interfaces and network. Weston processes untrusted client requests. Terminal output, clipboard protocols, project hooks and build scripts can affect the host. Open untrusted projects only from the agent account. Use a separate VM for intentionally hostile code.

Use a trusted checkout inside the main account's home. Review changes before installing. Keep secrets, migration reports and account data out of Git. Do not post private paths or credentials in issue reports. Report sensitive problems privately to the repository maintainer.
