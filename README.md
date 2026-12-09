# lagoon-dizzydig: Yukon Government - HPW - Digital Service Delivery Guide

## Introduction

The Digital Service Delivery Guide (a.k.a., DSDG or "DizzyDig") is a collection of
best-practice guidance and processes for designing and delivering government services
that are simple and fast and strive to improve the user experience.

This project was generated from
[lagoon-boutique-template](https://github.com/ytgov/lagoon-boutique-template).

## How to Contribute

See [CONTRIBUTING.md](CONTRIBUTING.md)

## Licence

Unless otherwise noted, the source code of this project is distributed under the
[MIT License](LICENSE).

## Requirements

- Install [ddev](https://ddev.readthedocs.io/en/stable/users/install/ddev-installation/) v1.24+.

## Installation

### Install the new site in a local development environment

1. Launch the development environment: `ddev start`
2. Visit the new site's Drupal installation page at `https://lagoon-dizzydig.ddev.site`.
3. Install the site with the following options:
   - Choose language: English
   - Installation profile: Minimal
   - Configure site: as desired but site settings will be overridden shortly.
     The site email address should be `eservices@yukon.ca` unless advised otherwise by eServices.
4. Override the system's site UUID from the value in `config/sync/system.site.yml`:
   `ddev drush cset system.site uuid <uuid value from system.site.yml>`
5. Import the template's default configuration: `ddev drush cim -y`
6. Genuflect to the Drupal God: `ddev drush cr`
7. Add the user created in step #3 to the Administrator role.
8. Verify there any errors shown on the Drupal
   [Status report](https://lagoon-quitpath-ca.ddev.site/admin/reports/status)
   are within reason.

## Yukon SSO (OpenID Connect)

Staff sign in with MyYukon through Yukon SSO, the OpenID Connect client
`generic` (redirect URL `/openid-connect/generic`). Its credentials and
endpoints differ for each environment (DEV, UAT, PROD), so `config/sync` holds
the placeholder `SEELOCALSETTINGS` and `settings.php` reads the real values
from these environment variables:

| Variable | Client setting |
|---|---|
| `OIDC_CLIENT_ID` | Client ID |
| `OIDC_CLIENT_SECRET` | Client secret |
| `OIDC_AUTHORIZATION_ENDPOINT` | Authorization endpoint |
| `OIDC_TOKEN_ENDPOINT` | Token endpoint |
| `OIDC_USERINFO_ENDPOINT` | UserInfo endpoint |

- On Lagoon, set them as runtime environment variables for each environment.
- On other servers, copy `web/sites/default/example.settings.local.php` to
  `web/sites/default/settings.local.php` (git ignores it) and fill in the
  values there.

Without all five, the client is turned off and the password login form shows
(`settings.php` overrides the button display to "Hidden"), as in DDEV and the
canary. With them, the login page shows only the "Log in with MyYukon" button,
and there's no password login at all (see below).

Never enter real values in the client's settings form: they would be saved to
config and exported to git. The canary fails if `config/sync` holds anything
other than the placeholder.

### Login standards

- **No prompt.** The client sends no `prompt`. MyYukon passes it on to Entra
  ID, which rejects it combined with the one MyYukon adds ("AADSTS90023:
  Unsupported 'prompt' value"). openid_connect 3.x gives new clients `login`,
  so check this after adding a client or upgrading from 1.x. The status report
  warns about it; that's expected. The canary fails if a client has a prompt.
- **No self-registration.** *Override registration settings* is off, so only
  existing accounts can sign in. An administrator creates each account; it's
  linked to MyYukon on its first sign-in by email (*Automatically connect
  existing users*, on). That's safe only if the site's MyYukon sign-in
  comes from Entra ID, which owns staff email addresses: confirm it with the
  MyYukon team for each site.
- **No password login.** "OpenID buttons display in user login form" is
  "Force replace" (`force_replace`), so the password form doesn't show, not
  even with `?showcore`. A password login bypasses MyYukon's sign-in checks,
  and removing someone's MyYukon access wouldn't remove it.
- **No password reset or JSON login.** The `myyukon_login` module (package
  `ytgov/myyukon-drupal-login`, required by the base) turns off
  `/user/password` (the canary checks it returns 403) and the JSON login
  (`POST /user/login?_format=json`, which accepts a password whatever the
  login page shows; it exists whenever the serialization module is on), and
  removes the login page's tabs. Staff have no passwords, and a reset would
  let anyone who can read a staff mailbox give the account one.
- **Break-glass access** is `drush user:login <name>` from a shell on the
  server, for a named administrator who normally signs in with MyYukon. It
  doesn't work for blocked accounts. Once named administrators can sign in,
  block the installer's account (`drush user:block admin`) on each server.
- **Button text.** `myyukon_login` labels the button "Log in with MyYukon". Its
  French version is an interface translation of that string, set on each
  site.
