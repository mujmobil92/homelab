#!/bin/sh
# /usr/local/bin/no-sftp - ForceCommand for shell accounts:
# allows a normal terminal, rejects SFTP/SCP (file transfer goes via *-sftp accounts).
case "$SSH_ORIGINAL_COMMAND" in
  *sftp-server*|*internal-sftp*|scp\ *)
    echo "SFTP/SCP is not allowed for this account. Use the *-sftp account." >&2
    exit 1 ;;
esac
if [ -n "$SSH_ORIGINAL_COMMAND" ]; then
  exec "$SHELL" -c "$SSH_ORIGINAL_COMMAND"
else
  exec "$SHELL" -l
fi
