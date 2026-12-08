# Deploying the Digital Service Delivery Guide

The guide runs on eServices' on-premises LAMP servers (UAT, then PROD). The
servers, the `deploy` account, the version-specific Composer and Drush
commands and the routine deployment steps are in eServices' internal wiki,
"Deploying Drupal sites to eServices' UAT and PROD environments". This file
covers what's specific to this site, starting with its first installation.

| Environment | Hostname | Branch |
|---|---|---|
| UAT | guide.test.yukon.ca | `release-1` |
| PROD | guide.yukon.ca | `prod` (later) |

## Requirements

- PHP 8.4 (the locked Symfony 8 packages need it), with its own PHP-FPM pool
  and Composer 2 for PHP 8.4.
- MariaDB 10.11 or later, an empty database and a user for it.
- Apache with `AllowOverride All` for the web root (`web/`), which holds
  Drupal's `.htaccess`.
- Outbound HTTPS to packagist.org, packages.drupal.org, github.com and
  raw.githubusercontent.com (Composer and the base image's patches) and to
  ftp.drupal.org (interface translations).
- The hostname routed to the server through Cloudflare and the Nginx proxy.

## First installation (UAT)

The site starts from a database and files built locally: the D7 content
migration runs only in DDEV (its modules are dev requirements). See
[dsdg_migrate's README](web/modules/custom/dsdg_migrate/README.md), "Rebuilding
for a server": it writes `dsdg-<stamp>.sql.gz` and `dsdg-<stamp>-files.tgz`.
Copy both to the server's `deploy` home directory (they hold staff names and
email addresses: delete them once installed).

Log each command and its output in the release's pull request, as the wiki
asks. As `deploy`, in the site's directory under `/var/www/`:

1. **Code.** Clone the repository on `release-1`, then install:

   ```bash
   git clone -b release-1 https://github.com/ytgov/lagoon-dizzydig.git .
   composer install --no-dev --optimize-autoloader
   ```

   Use the PHP 8.4 Composer command. Drush is `vendor/bin/drush`, run with
   PHP 8.4.

2. **Settings.** Copy `web/sites/default/example.settings.local.php` to
   `web/sites/default/settings.local.php` (mode 640) and fill in:
   - the database connection;
   - a new `hash_salt` (the file shows how to generate one);
   - `trusted_host_patterns`: `'^guide\.test\.yukon\.ca$'`;
   - `reverse_proxy_addresses`: the address Apache sees requests from (the
     Nginx proxy);
   - Matomo site 4 stays for UAT;
   - leave the `OIDC_*` values empty for now (step 7).

3. **Database.**

   ```bash
   gunzip -c ~/dsdg-<stamp>.sql.gz | vendor/bin/drush sql:cli
   ```

4. **Files.** The archive holds `web/sites/default/files/` and `private/`:

   ```bash
   tar -xzf ~/dsdg-<stamp>-files.tgz
   ```

   Make both writable by the PHP-FPM user (as for the other sites).

5. **Drupal.**

   ```bash
   vendor/bin/drush cr
   vendor/bin/drush updb -y
   vendor/bin/drush cim -y
   vendor/bin/drush locale:check && vendor/bin/drush locale:update
   vendor/bin/drush cim -y
   vendor/bin/drush cst
   vendor/bin/drush cr
   ```

   `cst` must report no differences. `locale:update` imports the theme's and
   modules' French interface translations; the second `cim` puts back any
   configuration translation it changed.

6. **Cron.** Add the deploy account's cron entry for the site, like the
   others:

   ```
   */15 * * * * cd /var/www/<site> && vendor/bin/drush cron --uri=https://guide.test.yukon.ca >/dev/null 2>&1
   ```

7. **Yukon SSO.** Ask the MyYukon team for a UAT client with this redirect
   (callback) URL:

   ```
   https://guide.test.yukon.ca/openid-connect/generic
   ```

   Put its client ID, client secret and the authorization, token and
   userinfo endpoints in the five `OIDC_*` lines of `settings.local.php`,
   then `vendor/bin/drush cr`. With all five set, the login page shows only
   "Log in with MyYukon"; with any of them empty, it shows the password
   form. Staff accounts were migrated without passwords and are matched by
   email address when they sign in.

8. **Administrator access.** The `admin` account has a random password
   nobody knows. Get a one-time login link from the server:

   ```bash
   vendor/bin/drush user:login --uri=https://guide.test.yukon.ca
   ```

   Then give staff their roles (editor, publisher, translator,
   site_administrator) at `/admin/people`.

9. **Smoke test** as in the wiki: English and French pages, a search, the
   admin UI, the status report, recent log messages, and a small edit that
   you then reverse. Also check an old French link (`/fr/node/263` redirects
   to its French page) and the feedback link under the footer's copyright.

## Later deployments

Follow the wiki's typical deployment procedure. For this site, step 9 (theme
assets) has nothing to build, and add `drush locale:check && drush
locale:update` before the final `cr` when a release changes translations.

## Refreshing UAT content from D7

Until the guide moves to D11 in production, UAT content can be refreshed by
rebuilding locally from a new D7 dump and repeating steps 3 to 5 and 8 (the
code, settings and cron stay). This replaces everything in UAT's database,
including edits made there.
