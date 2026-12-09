# Chat export 2026-12-09 (NPU fix session)

This is the OpenCode conversation that added the Hexagon v73 NPU support to
the Uke Fedora port. It is installed in the image under
`/usr/share/uke-npu/chat/` so it survives a full reflash of the tablet.

- `TRANSCRIPT.md` - readable transcript (user/assistant text and tool calls).
- `session.json` - the complete session: 542 messages and 965 parts
  (text, reasoning, tool calls) exported from the OpenCode SQLite store.

## Restore the session into OpenCode

OpenCode stores sessions in `~/.local/share/opencode/opencode-stable.db`
(SQLite). The helper inserts this session into an existing database:

```sh
# Stop OpenCode first, then:
sudo /usr/local/sbin/restore-uke-chat
# or, as a normal user with write access to your own store:
/usr/local/sbin/restore-uke-chat --database ~/.local/share/opencode/opencode-stable.db
```

The helper refuses to run while OpenCode is running, backs the database up,
skips the import if the session already exists and needs the same schema
version (`session_v2`, `session_message`, `session_part`). A different
OpenCode schema version may not import; the transcript remains readable.

## Reading it without OpenCode

```sh
less /usr/share/uke-npu/chat/TRANSCRIPT.md
```
