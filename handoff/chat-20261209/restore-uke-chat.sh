#!/usr/bin/env bash
# Restore the exported 2026-12-09 NPU session into an OpenCode SQLite store.
set -Eeuo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
export_file=/usr/share/uke-npu/chat/session.json
[[ -f $export_file ]] || export_file=$here/session.json
database=${XDG_DATA_HOME:-$HOME/.local/share}/opencode/opencode-stable.db

while (($#)); do
    case $1 in
        --database) (($# >= 2)) || { echo 'Missing value for --database' >&2; exit 2; }; database=$2; shift 2;;
        --export) (($# >= 2)) || { echo 'Missing value for --export' >&2; exit 2; }; export_file=$2; shift 2;;
        -h|--help) echo "Usage: $0 [--database DB] [--export JSON]"; exit 0;;
        *) echo "Unknown argument: $1" >&2; exit 2;;
    esac
done

[[ -s $export_file && -f $database && ! -L $database ]] || {
    echo "Need the export ($export_file) and an existing OpenCode database ($database)" >&2
    exit 1
}
if [[ ${UKE_CHAT_RESTORE_FORCE:-0} != 1 ]] &&
   { pgrep -x opencode >/dev/null 2>&1 || pgrep -f 'opencode.*(serve|tui)' >/dev/null 2>&1; }; then
    echo 'OpenCode is running. Stop it before restoring the session.' >&2
    exit 1
fi

python3 - "$export_file" "$database" <<'PY'
import json, shutil, sqlite3, sys, time
export_path, database = sys.argv[1], sys.argv[2]
data = json.load(open(export_path))
session = data['session']
db = sqlite3.connect(database)
tables = {r[0] for r in db.execute("select name from sqlite_master where type='table'")}
required = {'session_v2', 'session_message', 'session_part'}
if not required <= tables:
    raise SystemExit('The database schema is not compatible: missing ' + ', '.join(sorted(required - tables)))
if db.execute('select 1 from session_v2 where id=?', (session['id'],)).fetchone():
    raise SystemExit('The session already exists in this database; nothing to do.')
backup = database + '.before-uke-chat-' + time.strftime('%Y%m%d%H%M%S')
shutil.copy2(database, backup)
print('backup:', backup)
columns = [r[1] for r in db.execute('pragma table_info(session_v2)')]
row = [session.get(c) for c in columns]
db.execute('insert into session_v2 (%s) values (%s)' % (','.join(columns), ','.join('?' * len(columns))), row)
for table, key in (('session_message', 'session_id'), ('session_part', 'session_id')):
    names = [r[1] for r in db.execute(f'pragma table_info({table})')]
    for item in data['messages' if table == 'session_message' else 'parts']:
        db.execute('insert into %s (%s) values (%s)' % (table, ','.join(names), ','.join('?' * len(names))),
                   [item.get(n) for n in names])
db.commit()
print('restored session', session['id'], 'with', len(data['messages']), 'messages')
PY

echo 'Start OpenCode and open the restored session from the session list.'
