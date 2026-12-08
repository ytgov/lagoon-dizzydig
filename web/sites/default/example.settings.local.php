<?php

/**
 * @file
 * Example of this server's settings.local.php (not for Lagoon).
 *
 * Copy to settings.local.php in this directory, which git ignores, and fill
 * in this environment's values. settings.php includes it near the end. Keep
 * it readable only by the web server and the deploy account (mode 640).
 *
 * On Lagoon, settings.php sets the database, hash salt, reverse proxy and
 * trusted hosts from Lagoon's variables; on any other server (LAMP) this
 * file must set them.
 */

// Database. The server's MariaDB, or its load balancer's port.
$databases['default']['default'] = [
  'driver' => 'mysql',
  'host' => '',
  'port' => 3306,
  'database' => '',
  'username' => '',
  'password' => '',
  'prefix' => '',
  'collation' => 'utf8mb4_general_ci',
];

// A long random string, different in each environment. Generate one with:
// drush php:eval 'echo \Drupal\Component\Utility\Crypt::randomBytesBase64(55), "\n";'
$settings['hash_salt'] = '';

// The site's hostnames, as anchored regular expressions.
$settings['trusted_host_patterns'] = [
  // '^example\.yukon\.ca$',
];

// Drupal sits behind a proxy that terminates TLS. List the addresses the
// web server sees requests coming from, so Drupal trusts their
// X-Forwarded-* headers (client address, HTTPS).
$settings['reverse_proxy'] = TRUE;
$settings['reverse_proxy_addresses'] = [
  // '192.0.2.10',
];

// Not production: send analytics to eServices' Matomo UAT site (4) instead
// of the site's own (config/sync holds production's). Remove on PROD.
$config['matomo.settings']['site_id'] = 4;

// Yukon SSO (OpenID Connect "generic" client). DEV, UAT and PROD each have
// their own client and endpoints; eServices provides them. settings.php reads
// these variables. Leave any of them empty to turn Yukon SSO off and keep the
// password login form.
putenv('OIDC_CLIENT_ID=');
putenv('OIDC_CLIENT_SECRET=');
putenv('OIDC_AUTHORIZATION_ENDPOINT=');
putenv('OIDC_TOKEN_ENDPOINT=');
putenv('OIDC_USERINFO_ENDPOINT=');
