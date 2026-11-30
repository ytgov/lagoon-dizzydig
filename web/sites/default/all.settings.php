<?php

/**
 * @file
 * Shared settings for all environments.
 */

// YG-standard Drupal configuration.
$settings['config_sync_directory'] = '../config/sync';

// No browser (HTML5) form validation: Drupal's own validation messages are
// consistent and accessible. This is Drupal 12's default
// (https://www.drupal.org/node/3537128).
$settings['enable_html5_validation'] = FALSE;

// YG-standard Matomo URLs.
$config['matomo.settings']['url_http'] = 'https://analytics.gov.yk.ca/';
$config['matomo.settings']['url_https'] = 'https://analytics.gov.yk.ca/';
