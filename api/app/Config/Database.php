<?php

namespace Config;

use CodeIgniter\Database\Config;

/**
 * Database Configuration
 */
class Database extends Config
{
    /**
     * The directory that holds the Migrations and Seeds directories.
     */
    public string $filesPath = APPPATH . 'Database' . DIRECTORY_SEPARATOR;

    /**
     * Lets you choose which connection group to use if no other is specified.
     */
    public string $defaultGroup = 'default';

    /**
     * The default database connection.
     *
     * @var array<string, mixed>
     */
    public array $default = [
        'DSN'        => '',
        'hostname'   => 'localhost',
        'username'   => '',
        'password'   => '',
        'database'   => '',
        'schema'     => 'public',
        'DBDriver'   => 'Postgre',
        'DBPrefix'   => '',
        'pConnect'   => false,
        'DBDebug'    => true,
        'charset'    => 'utf8',
        'swapPre'    => '',
        'failover'   => [],
        'port'       => 5432,
        'sslmode'    => 'require',
        'options'    => '',
        'dateFormat' => [
            'date'     => 'Y-m-d',
            'datetime' => 'Y-m-d H:i:s',
            'time'     => 'H:i:s',
        ],
    ];

    //    /**
    //     * Sample database connection for SQLite3.
    //     *
    //     * @var array<string, mixed>
    //     */
    //    public array $default = [
    //        'database'    => 'database.db',
    //        'DBDriver'    => 'SQLite3',
    //        'DBPrefix'    => '',
    //        'DBDebug'     => true,
    //        'swapPre'     => '',
    //        'failover'    => [],
    //        'foreignKeys' => true,
    //        'busyTimeout' => 1000,
    //        'synchronous' => null,
    //        'dateFormat'  => [
    //            'date'     => 'Y-m-d',
    //            'datetime' => 'Y-m-d H:i:s',
    //            'time'     => 'H:i:s',
    //        ],
    //    ];

    //    /**
    //     * Sample database connection for Postgre.
    //     *
    //     * @var array<string, mixed>
    //     */
    //    public array $default = [
    //        'DSN'        => '',
    //        'hostname'   => 'localhost',
    //        'username'   => 'root',
    //        'password'   => 'root',
    //        'database'   => 'ci4',
    //        'schema'     => 'public',
    //        'DBDriver'   => 'Postgre',
    //        'DBPrefix'   => '',
    //        'pConnect'   => false,
    //        'DBDebug'    => true,
    //        'charset'    => 'utf8',
    //        'swapPre'    => '',
    //        'failover'   => [],
    //        'port'       => 5432,
    //        'dateFormat' => [
    //            'date'     => 'Y-m-d',
    //            'datetime' => 'Y-m-d H:i:s',
    //            'time'     => 'H:i:s',
    //        ],
    //    ];

    //    /**
    //     * Sample database connection for SQLSRV.
    //     *
    //     * @var array<string, mixed>
    //     */
    //    public array $default = [
    //        'DSN'        => '',
    //        'hostname'   => 'localhost',
    //        'username'   => 'root',
    //        'password'   => 'root',
    //        'database'   => 'ci4',
    //        'schema'     => 'dbo',
    //        'DBDriver'   => 'SQLSRV',
    //        'DBPrefix'   => '',
    //        'pConnect'   => false,
    //        'DBDebug'    => true,
    //        'charset'    => 'utf8',
    //        'swapPre'    => '',
    //        'encrypt'    => false,
    //        'failover'   => [],
    //        'port'       => 1433,
    //        'dateFormat' => [
    //            'date'     => 'Y-m-d',
    //            'datetime' => 'Y-m-d H:i:s',
    //            'time'     => 'H:i:s',
    //        ],
    //    ];

    //    /**
    //     * Sample database connection for OCI8.
    //     *
    //     * You may need the following environment variables:
    //     *   NLS_LANG                = 'AMERICAN_AMERICA.UTF8'
    //     *   NLS_DATE_FORMAT         = 'YYYY-MM-DD HH24:MI:SS'
    //     *   NLS_TIMESTAMP_FORMAT    = 'YYYY-MM-DD HH24:MI:SS'
    //     *   NLS_TIMESTAMP_TZ_FORMAT = 'YYYY-MM-DD HH24:MI:SS'
    //     *
    //     * @var array<string, mixed>
    //     */
    //    public array $default = [
    //        'DSN'        => 'localhost:1521/FREEPDB1',
    //        'username'   => 'root',
    //        'password'   => 'root',
    //        'DBDriver'   => 'OCI8',
    //        'DBPrefix'   => '',
    //        'pConnect'   => false,
    //        'DBDebug'    => true,
    //        'charset'    => 'AL32UTF8',
    //        'swapPre'    => '',
    //        'failover'   => [],
    //        'dateFormat' => [
    //            'date'     => 'Y-m-d',
    //            'datetime' => 'Y-m-d H:i:s',
    //            'time'     => 'H:i:s',
    //        ],
    //    ];

    /**
     * This database connection is used when running PHPUnit database tests.
     *
     * @var array<string, mixed>
     */
    public array $tests = [
        'DSN'         => '',
        'hostname'    => '127.0.0.1',
        'username'    => '',
        'password'    => '',
        'database'    => ':memory:',
        'DBDriver'    => 'SQLite3',
        'DBPrefix'    => 'db_',  // Needed to ensure we're working correctly with prefixes live. DO NOT REMOVE FOR CI DEVS
        'pConnect'    => false,
        'DBDebug'     => true,
        'charset'     => 'utf8',
        'DBCollat'    => '',
        'swapPre'     => '',
        'encrypt'     => false,
        'compress'    => false,
        'strictOn'    => true,
        'failover'    => [],
        'port'        => 3306,
        'foreignKeys' => true,
        'busyTimeout' => 1000,
        'synchronous' => null,
        'dateFormat'  => [
            'date'     => 'Y-m-d',
            'datetime' => 'Y-m-d H:i:s',
            'time'     => 'H:i:s',
        ],
    ];

    public function __construct()
    {
        parent::__construct();

        // Ensure that we always set the database group to 'tests' if
        // we are currently running an automated test suite, so that
        // we don't overwrite live data on accident.
        if (ENVIRONMENT === 'testing') {
            $this->defaultGroup = 'tests';
        }

        // Pastikan grup default, web, dan mobile selalu membaca konfigurasi dari environment variables
        // (mendukung format titik CI4, underscore OS/Render, serta fallback DB_* / grup default).
        $this->applyEnvToGroup('default');
        $this->applyEnvToGroup('web', 'default');
        $this->applyEnvToGroup('mobile', 'default');
    }

    private function applyEnvToGroup(string $group, ?string $fallbackGroup = null): void
    {
        $upper = strtoupper($group);

        $map = [
            'hostname' => [
                "database.{$group}.hostname",
                "database_{$group}_hostname",
                "DATABASE_{$upper}_HOSTNAME",
                "DB_{$upper}_HOST",
            ],
            'database' => [
                "database.{$group}.database",
                "database_{$group}_database",
                "DATABASE_{$upper}_DATABASE",
                "DB_{$upper}_DATABASE",
            ],
            'username' => [
                "database.{$group}.username",
                "database_{$group}_username",
                "DATABASE_{$upper}_USERNAME",
                "DB_{$upper}_USERNAME",
            ],
            'password' => [
                "database.{$group}.password",
                "database_{$group}_password",
                "DATABASE_{$upper}_PASSWORD",
                "DB_{$upper}_PASSWORD",
            ],
            'DBDriver' => [
                "database.{$group}.DBDriver",
                "database_{$group}_DBDriver",
                "DATABASE_{$upper}_DBDRIVER",
                "DB_{$upper}_DRIVER",
            ],
            'port' => [
                "database.{$group}.port",
                "database_{$group}_port",
                "DATABASE_{$upper}_PORT",
                "DB_{$upper}_PORT",
            ],
            'schema' => [
                "database.{$group}.schema",
                "database_{$group}_schema",
                "DATABASE_{$upper}_SCHEMA",
                "DB_{$upper}_SCHEMA",
            ],
            'sslmode' => [
                "database.{$group}.sslmode",
                "database_{$group}_sslmode",
                "DATABASE_{$upper}_SSLMODE",
                "DB_{$upper}_SSLMODE",
            ],
            'options' => [
                "database.{$group}.options",
                "database_{$group}_options",
                "DATABASE_{$upper}_OPTIONS",
                "DB_{$upper}_OPTIONS",
            ],
        ];

        // Alias generik DB_* hanya dipakai sebagai fallback untuk grup 'default'
        // agar kredensial khusus grup 'web' dan 'mobile' tidak tertimpa secara diam-diam.
        if ($group === 'default') {
            $map['hostname'][] = 'DB_HOST';
            $map['database'][] = 'DB_DATABASE';
            $map['username'][] = 'DB_USERNAME';
            $map['password'][] = 'DB_PASSWORD';
            $map['DBDriver'][] = 'DB_DRIVER';
            $map['port'][]     = 'DB_PORT';
            $map['schema'][]   = 'DB_SCHEMA';
            $map['sslmode'][]  = 'DB_SSLMODE';
            $map['options'][]  = 'DB_OPTIONS';
        }

        foreach ($map as $field => $envKeys) {
            $val = null;
            foreach ($envKeys as $key) {
                $candidate = env($key);
                if ($candidate !== null && $candidate !== '') {
                    $val = is_string($candidate) ? trim($candidate, '\'"') : $candidate;
                    break;
                }
            }

            if ($val !== null && $val !== '') {
                $this->{$group}[$field] = $field === 'port' ? (int) $val : $val;
            } elseif ($fallbackGroup !== null) {
                $current  = $this->{$group}[$field] ?? '';
                $fallback = $this->{$fallbackGroup}[$field] ?? '';
                $isDefaultPlaceholder = ($field === 'hostname' && in_array($current, ['', 'localhost', '127.0.0.1'], true))
                    || ($field !== 'hostname' && ($current === '' || $current === null));

                if ($isDefaultPlaceholder && $fallback !== '' && $fallback !== null) {
                    $this->{$group}[$field] = $field === 'port' ? (int) $fallback : $fallback;
                }
            }
        }
    }
    public array $web = [
        'DSN'        => '',
        'hostname'   => 'localhost',
        'username'   => '',
        'password'   => '',
        'database'   => '',
        'schema'     => 'public',
        'DBDriver'   => 'Postgre',
        'DBPrefix'   => '',
        'pConnect'   => false,
        'DBDebug'    => true,
        'charset'    => 'utf8',
        'swapPre'    => '',
        'failover'   => [],
        'port'       => 5432,
        'sslmode'    => 'require',
        'options'    => '',
        'dateFormat' => [
            'date'     => 'Y-m-d',
            'datetime' => 'Y-m-d H:i:s',
            'time'     => 'H:i:s',
        ],
    ];

    public array $mobile = [
        'DSN'        => '',
        'hostname'   => 'localhost',
        'username'   => '',
        'password'   => '',
        'database'   => '',
        'schema'     => 'public',
        'DBDriver'   => 'Postgre',
        'DBPrefix'   => '',
        'pConnect'   => false,
        'DBDebug'    => true,
        'charset'    => 'utf8',
        'swapPre'    => '',
        'failover'   => [],
        'port'       => 5432,
        'sslmode'    => 'require',
        'options'    => '',
        'dateFormat' => [
            'date'     => 'Y-m-d',
            'datetime' => 'Y-m-d H:i:s',
            'time'     => 'H:i:s',
        ],
    ];
}
