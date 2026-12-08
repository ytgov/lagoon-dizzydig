#!/usr/bin/env bash
#
# Rebuilds the local DDEV site from scratch with content migrated from a D7
# DSDG production dump, and exports it for a server (UAT, later PROD):
#
#   1. snapshot the current local database (ddev snapshot)
#   2. load the D7 dump into the d7 database and its files into private/d7
#   3. install the site from config/sync (an empty database)
#   4. enable the migration modules and run every dsdg migration
#   5. import interface translations, put config back, index search
#   6. report counts to compare with D7
#   7. uninstall the migration modules (they're dev-only: a server's
#      composer install --no-dev doesn't have them)
#   8. export the database and the files
#
# Usage (from the site root):
#   web/modules/custom/dsdg_migrate/scripts/rebuild.sh --sql D7.sql[.gz] --files D7-files.tgz [--out DIR] [--yes]
#
#   --sql FILE    the D7 DSDG database dump (.sql or .sql.gz)
#   --files FILE  the D7 files archive (.tgz whose top folder is files/)
#   --out DIR     where the exports go (default: ~/dsdg-exports). Keep them
#                 out of the repository: they hold staff names and emails.
#   --yes         don't ask before replacing the local database
#
# Writes to DIR:
#   dsdg-<stamp>.sql.gz     the D11 database (cache, session and log tables
#                           as structure only)
#   dsdg-<stamp>-files.tgz  web/sites/default/files and private/ (without
#                           private/d7), to extract in the site root
#   dsdg-<stamp>.log        everything the commands printed
#
# Needs web/sites/default/settings.local.php with the migrate database and
# config_exclude_modules (see ../README.md, Setup). The snapshot from step 1
# restores the previous local site: ddev snapshot restore <name>.

set -euo pipefail

sql='' files='' out="$HOME/dsdg-exports" yes=0
while [ $# -gt 0 ]; do
  case $1 in
    --sql) sql=$2; shift 2 ;;
    --files) files=$2; shift 2 ;;
    --out) out=$2; shift 2 ;;
    --yes) yes=1; shift ;;
    -h|--help) sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

die() { echo "ERROR: $*" >&2; exit 1; }
step() { printf '\n==> %s\n' "$*"; }

[ -f "$sql" ] || die "--sql: no such file: ${sql:-(none given)}"
[ -f "$files" ] || die "--files: no such file: ${files:-(none given)}"
if [ ! -f composer.json ] || [ ! -d config/sync ] || [ ! -d .ddev ]; then
  die "run this from the site root"
fi
[ -f web/sites/default/settings.local.php ] || die "web/sites/default/settings.local.php is missing (see the README, Setup)"
grep -q "\$databases\['migrate'\]" web/sites/default/settings.local.php || die "settings.local.php has no migrate database"
grep -q "config_exclude_modules" web/sites/default/settings.local.php || die "settings.local.php has no config_exclude_modules"
tar -tzf "$files" 2>/dev/null | head -1 | grep -q '^files/' || die "$files: its top folder isn't files/"

sql=$(cd "$(dirname "$sql")" && pwd)/$(basename "$sql")
files=$(cd "$(dirname "$files")" && pwd)/$(basename "$files")
mkdir -p "$out"
out=$(cd "$out" && pwd)
stamp=$(date +%Y%m%d-%H%M)
log="$out/dsdg-$stamp.log"
: >"$log"

# Runs a command, logging its output; shows the log's tail if it fails.
run() {
  # Never show a password.
  echo "    $*" | sed -E 's/(--account-pass=)[^ ]*/\1*****/'
  if ! "$@" >>"$log" 2>&1; then
    echo "    FAILED. Last lines of $log:" >&2
    tail -20 "$log" | sed 's/^/      /' >&2
    exit 1
  fi
}

if [ "$yes" != 1 ]; then
  printf 'This replaces the local site'"'"'s database (a snapshot is taken first). Continue? [y/N] '
  read -r answer
  case $answer in y|Y|yes) ;; *) echo "Stopped."; exit 1 ;; esac
fi

step "Snapshot the current local database"
ddev describe -j 2>/dev/null | grep -q '"status": *"running"' || run ddev start
run ddev snapshot --name "before-dsdg-rebuild-$stamp"
echo "    restore with: ddev snapshot restore before-dsdg-rebuild-$stamp"

step "Load the D7 dump"
run ddev import-db --database=d7 --file="$sql"
rm -rf private/d7/sites/default/files
mkdir -p private/d7/sites/default
run tar -xzf "$files" -C private/d7/sites/default

step "Install the site from config/sync"
profile=$(sed -n 's/^profile: *//p' config/sync/core.extension.yml)
# A random password nobody sees: staff sign in with MyYukon, and
# administrators get in with drush user:login.
pass=$(openssl rand -base64 24)
run ddev drush site:install "$profile" --existing-config -y \
  --account-name=admin --account-mail=eservices@yukon.ca --account-pass="$pass"
unset pass

step "Migrate"
run ddev drush en -y migrate migrate_drupal migrate_plus migrate_tools dsdg_migrate
run ddev drush cim -y
# Two D7 bean files are missing from production, so dsdg_file always
# reports 2 failures; --continue-on-failure carries on past them.
ddev drush migrate:import --tag=dsdg --execute-dependencies --continue-on-failure >>"$log" 2>&1 || true
ddev drush migrate:status --tag=dsdg 2>&1 | tee -a "$log" | sed 's/^/    /'
# Uninstalling the modules drops the messages, so keep them in the log.
for migration in $(ddev drush migrate:status --tag=dsdg --field=id 2>/dev/null | tr -d '\r'); do
  {
    printf '\n--- migrate:messages %s\n' "$migration"
    ddev drush migrate:messages "$migration" --format=tsv --fields=source_ids_hash,level,message 2>&1 || true
  } >>"$log"
done
echo "    messages for each migration are in $log"

step "Translations, config and search"
run ddev drush locale:check
run ddev drush locale:update
run ddev drush cim -y
run ddev drush search-api:index
run ddev drush cr

step "Counts (compare with D7)"
q() { ddev drush sql:query "$1" 2>/dev/null | tr -d '\r'; }
printf '    %-40s %s\n' \
  "users (without admin)" "$(q 'SELECT COUNT(*) FROM users WHERE uid > 1')" \
  "content pages, English" "$(q "SELECT COUNT(*) FROM node_field_data WHERE type = 'content_page' AND langcode = 'en'")" \
  "content pages, French" "$(q "SELECT COUNT(*) FROM node_field_data WHERE type = 'content_page' AND langcode = 'fr'")" \
  "published translations" "$(q 'SELECT COUNT(*) FROM node_field_data WHERE status = 1')" \
  "node revisions" "$(q 'SELECT COUNT(*) FROM node_revision')" \
  "pending revisions (not default)" "$(q 'SELECT COUNT(*) FROM node_revision r JOIN node n ON n.nid = r.nid WHERE r.vid > n.vid')" \
  "categories" "$(q 'SELECT COUNT(*) FROM taxonomy_term_data')" \
  "files" "$(q 'SELECT COUNT(*) FROM file_managed')" \
  "menu links" "$(q 'SELECT COUNT(*) FROM menu_link_content')" \
  "URL aliases" "$(q 'SELECT COUNT(*) FROM path_alias')" \
  "redirects" "$(q 'SELECT COUNT(*) FROM redirect')" \
  "search items indexed" "$(q 'SELECT COUNT(*) FROM search_api_item')" \
  | tee -a "$log"
printf '    %-40s %s\n' \
  "D7: published nodes" "$(q 'SELECT COUNT(*) FROM d7.node WHERE status = 1')" \
  "D7: nodes" "$(q 'SELECT COUNT(*) FROM d7.node')" \
  "D7: URL aliases" "$(q 'SELECT COUNT(*) FROM d7.url_alias')" \
  "D7: files" "$(q 'SELECT COUNT(*) FROM d7.file_managed')" \
  | tee -a "$log"

step "Uninstall the migration modules"
run ddev drush pmu -y dsdg_migrate migrate_tools migrate_plus migrate_drupal migrate phpass
run ddev drush cr
cst=$(ddev drush config:status 2>&1 || true)
echo "$cst" >>"$log"
case $cst in
  *"No differences"*) echo "    config: no differences from config/sync" ;;
  *) printf '%s\n' "$cst"; die "config differs from config/sync after the rebuild (see above)" ;;
esac

step "Export"
db="$out/dsdg-$stamp.sql.gz"
ddev drush sql:dump --structure-tables-key=common --extra-dump=--no-tablespaces 2>>"$log" | gzip -9 >"$db"
gzip -t "$db" || die "the database export is corrupt"
[ "$(gzcat "$db" | tail -1 | grep -c 'Dump completed')" = 1 ] || die "the database export is incomplete (see $log)"
ddev mutagen sync >/dev/null 2>&1 || true
archive="$out/dsdg-$stamp-files.tgz"
# Generated files (aggregated CSS/JS, image styles, Twig cache) are left
# out: the server builds its own.
tar -czf "$archive" \
  --exclude='web/sites/default/files/css' \
  --exclude='web/sites/default/files/js' \
  --exclude='web/sites/default/files/php' \
  --exclude='web/sites/default/files/styles' \
  --exclude='private/d7' \
  web/sites/default/files private
chmod 600 "$db" "$archive" "$log"
du -h "$db" "$archive" | sed 's/^/    /'

echo
echo "Done. The local site now matches the export (migration modules uninstalled)."
echo "To run migrations again locally, rerun this script or follow the README's Setup."
