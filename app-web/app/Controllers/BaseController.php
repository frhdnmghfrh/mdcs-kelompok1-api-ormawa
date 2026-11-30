<?php

namespace App\Controllers;

use App\Libraries\ApiClient;
use CodeIgniter\Controller;
use CodeIgniter\HTTP\CLIRequest;
use CodeIgniter\HTTP\IncomingRequest;
use CodeIgniter\HTTP\RedirectResponse;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;
use CodeIgniter\Session\Session;
use Psr\Log\LoggerInterface;

abstract class BaseController extends Controller
{
    protected Session $session;
    protected ApiClient $api;

    /**
     * @param CLIRequest|IncomingRequest $request
     */
    public function initController(RequestInterface $request, ResponseInterface $response, LoggerInterface $logger)
    {
        $this->helpers = ['url', 'form'];
        parent::initController($request, $response, $logger);

        $this->session = service('session');
        $this->api     = new ApiClient();
    }

    protected function currentUser(): ?array
    {
        $u = $this->session->get('auth_user');

        return is_array($u) ? $u : null;
    }

    protected function isAdmin(): bool
    {
        return ($this->currentUser()['role'] ?? '') === 'admin';
    }

    protected function isPengurus(): bool
    {
        return ($this->currentUser()['role'] ?? '') === 'pengurus';
    }

    protected function managedUkmId(): ?int
    {
        $id = $this->currentUser()['id_ukm'] ?? null;

        return ($id !== null && $id !== '') ? (int) $id : null;
    }

    protected function canManageUkm(int $idUkm): bool
    {
        return $this->isAdmin() || ($this->isPengurus() && $this->managedUkmId() === $idUkm);
    }

    protected function clearAuthSession(): void
    {
        $this->session->remove(['auth_token', 'auth_user', 'auth_expires_at']);
    }

    /**
     * Jika Web API membalas 401 (token kedaluwarsa / tidak valid), bersihkan sesi dan arahkan ke Login.
     */
    protected function handleUnauthorized(array $res): ?RedirectResponse
    {
        if (($res['code'] ?? 0) === 401) {
            $this->clearAuthSession();

            return redirect()->to('/login')->with(
                'warning',
                'Sesi autentikasi Anda berakhir atau tidak valid (HTTP 401). Silakan login ulang.'
            );
        }

        return null;
    }

    /**
     * Menyusun data global untuk seluruh view agar konsisten.
     */
    protected function viewData(array $extra = []): array
    {
        $user = $this->currentUser();

        return array_merge([
            'pageTitle'        => 'Web Admin Ormawa TRPL Polmed',
            'activeMenu'       => '',
            'user'             => $user,
            'isAdmin'          => $this->isAdmin(),
            'isPengurus'       => $this->isPengurus(),
            'managedUkmId'     => $this->managedUkmId(),
            'apiBaseUrl'       => $this->api->getBaseUrl(),
            'apiDefaultUrl'    => $this->api->getDefaultBaseUrl(),
            'apiHasCustomUrl'  => $this->api->hasCustomBaseUrl(),
            'apiSwaggerUrl'    => $this->api->getSwaggerUrl(),
            'flashSuccess'     => $this->session->getFlashdata('success'),
            'flashError'       => $this->session->getFlashdata('error'),
            'flashWarning'     => $this->session->getFlashdata('warning'),
            'flashConflict'    => $this->session->getFlashdata('conflict'),
            'validationErrors' => $this->session->getFlashdata('validation_errors') ?? [],
            'openModal'        => $this->session->getFlashdata('open_modal'),
            'oldInput'         => $this->session->getFlashdata('old_input') ?? [],
        ], $extra);
    }
}
