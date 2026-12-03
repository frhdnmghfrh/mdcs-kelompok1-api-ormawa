<?php

namespace Config;

use CodeIgniter\Config\BaseConfig;
use CodeIgniter\Log\Handlers\ErrorlogHandler;
use CodeIgniter\Log\Handlers\FileHandler;
use CodeIgniter\Log\Handlers\HandlerInterface;

class Logger extends BaseConfig
{
    public $threshold = (ENVIRONMENT === 'production') ? 4 : 9;

    public string $dateFormat = 'Y-m-d H:i:s';

    /**
     * @var array<class-string<HandlerInterface>, array<string, int|list<string>|string>>
     */
    public array $handlers = [
        ErrorlogHandler::class => [
            'handles' => [
                'critical',
                'alert',
                'emergency',
                'debug',
                'error',
                'info',
                'notice',
                'warning',
            ],
            'messageType' => ErrorlogHandler::TYPE_OS,
        ],

        FileHandler::class => [
            'handles' => [
                'critical',
                'alert',
                'emergency',
                'debug',
                'error',
                'info',
                'notice',
                'warning',
            ],
            'fileExtension'   => '',
            'filePermissions' => 0644,
            'path'            => '',
        ],
    ];

    public function __construct()
    {
        parent::__construct();

        // Hindari crash jika direktori/file log tidak bisa ditulis di container;
        // log tetap terkirim ke stderr (Render Dashboard Logs) melalui ErrorlogHandler.
        if (isset($this->handlers[FileHandler::class])) {
            $fileConfig = $this->handlers[FileHandler::class];
            $logPath    = (string) ($fileConfig['path'] ?? '');
            $logDir     = $logPath !== '' ? rtrim($logPath, '\\/') : rtrim(WRITEPATH, '\\/') . DIRECTORY_SEPARATOR . 'logs';
            $ext        = (string) ($fileConfig['fileExtension'] ?? '');
            $ext        = $ext !== '' ? ltrim($ext, '.') : 'log';
            $logFile    = $logDir . DIRECTORY_SEPARATOR . 'log-' . date('Y-m-d') . '.' . $ext;

            $canWrite = is_dir($logDir)
                && is_writable($logDir)
                && (! is_file($logFile) || is_writable($logFile));

            if (! $canWrite) {
                unset($this->handlers[FileHandler::class]);
            }
        }
    }
}
