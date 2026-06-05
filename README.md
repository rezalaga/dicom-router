# SATUSEHAT DICOM Router Deployment (Docker)

Panduan instalasi SATUSEHAT DICOM Router menggunakan Docker Engine pada CentOS / AlmaLinux / Rocky Linux.

## Prasyarat

* Server Linux (CentOS 9 Stream, AlmaLinux 9, Rocky Linux 9)
* Akses root atau sudo
* Firewall dapat membuka port yang diperlukan
* Kredensial SATUSEHAT:

  * Organization ID
  * Client ID
  * Secret Key

---

# 1. Install Docker Engine

## Tambahkan Repository Docker

```bash
sudo dnf -y install dnf-plugins-core

sudo dnf config-manager \
    --add-repo https://download.docker.com/linux/centos/docker-ce.repo
```

## Install Docker

```bash
sudo dnf install -y \
    docker-ce \
    docker-ce-cli \
    containerd.io \
    docker-buildx-plugin \
    docker-compose-plugin
```

## Aktifkan Docker

```bash
sudo systemctl enable --now docker
```

Verifikasi:

```bash
sudo systemctl status docker
```

---

# 2. Persiapan Direktori

Buat direktori kerja:

```bash
sudo mkdir -p /opt/dicom-router

cd /opt/dicom-router
```

Struktur direktori:

```text
/opt/dicom-router
├── docker-compose.yml
├── .env
├── router.conf
└── incoming/
```

---

# 3. Buat File Konfigurasi

## 3.1 docker-compose.yml

Buat file:

```bash
nano docker-compose.yml
```

Isi:

```yaml
version: "3.8"

services:
  dicom-router:
    image: registry.dto.kemkes.go.id/pub/dicom-router:latest
    container_name: dicom-router
    restart: always

    env_file:
      - .env

    ports:
      - "11112:11112"
      - "8080:8080"

    volumes:
      - ./router.conf:/app/router.conf
      - ./incoming:/in

    networks:
      - dicom-network

  portainer:
    image: portainer/portainer-ce:latest
    container_name: portainer
    restart: always

    ports:
      - "9000:9000"
      - "8000:8000"

    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
      - portainer_data:/data

    networks:
      - dicom-network

volumes:
  portainer_data:

networks:
  dicom-network:
    driver: bridge
```

---

## 3.2 .env.copy

Buat file:

```bash
nano .env.copy
```

Isi:

```env
# ==================================
# SATUSEHAT CREDENTIAL
# ==================================
ORG_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
CLIENT_ID=xxxxxxxxxxxxxxxxxxxxxxxx
SECRET_KEY=xxxxxxxxxxxxxxxxxxxxxxxx

# ==================================
# WEBHOOK SIMGOS
# ==================================
SIMGOS_URL=http://IP_SIMGOS/webservice/kemkes/ihs/imagingstudy/webhook
SIMGOS_USER=admin
SIMGOS_PASSWORD=123456

# ==================================
# PACS / DCM4CHEE
# ==================================
CALLING_AE=DCM4CHEE
```

Salin menjadi file `.env`:

```bash
cp .env.copy .env
```

---

## 3.3 router.conf

Buat file:

```bash
nano router.conf
```

Isi:

```ini
[satusehat]
url = https://api-satusehat.kemkes.go.id
dicom_pathsuffix = /dicom/v1/dicomWeb/studies
fhir_pathsuffix = /fhir-r4/v1
tz_name = Asia/Jakarta

ae_title = DCMROUTER
dicom_port = 11112

dcm_dir = /in/

http_port = 8080

mroc_client_url = http://localhost:8000

webhook_url = http://IP_SIMGOS/webservice/kemkes/ihs/imagingstudy/webhook
webhook_user = admin
webhook_password = 123456

auto_delete_incoming = true

[satusehat.default]
organization_id = ORG_ID
client_key = CLIENT_ID
secret_key = SECRET_KEY
calling_ae_title = DCM4CHEE

[satusehat.microdicom]
organization_id = ORG_ID
client_key = CLIENT_ID
secret_key = SECRET_KEY
calling_ae_title = MICRODICOM

[satusehat.dicomsend]
organization_id = ORG_ID
client_key = CLIENT_ID
secret_key = SECRET_KEY
calling_ae_title = DCMSEND
```

---

# 4. Menjalankan Container

```bash
sudo docker compose up -d
```

Verifikasi:

```bash
sudo docker ps
```

---

# 5. Konfigurasi Firewall

Buka port DICOM Router:

```bash
sudo firewall-cmd --permanent --add-port=11112/tcp
sudo firewall-cmd --permanent --add-port=8080/tcp
```

Buka port Portainer:

```bash
sudo firewall-cmd --permanent --add-port=9000/tcp
sudo firewall-cmd --permanent --add-port=8000/tcp
```

Reload firewall:

```bash
sudo firewall-cmd --reload
```

Verifikasi:

```bash
sudo firewall-cmd --list-ports
```

---

# 6. Monitoring Menggunakan Portainer

Akses:

```text
http://IP_SERVER:9000
```

Pada akses pertama:

1. Buat akun administrator.
2. Pilih Docker Environment.
3. Hubungkan ke Docker lokal.
4. Monitoring container `dicom-router`.

---

# 7. Verifikasi DICOM Router

Cek log:

```bash
sudo docker logs -f dicom-router
```

Pastikan service berjalan normal dan mendengarkan pada port berikut:

| Service              | Port  |
| -------------------- | ----- |
| DICOM Listener       | 11112 |
| HTTP API             | 8080  |
| Portainer UI         | 9000  |
| Portainer Edge Agent | 8000  |

---

# Troubleshooting

## Restart Container

```bash
sudo docker compose restart
```

## Stop Container

```bash
sudo docker compose down
```

## Update Image

```bash
sudo docker compose pull
sudo docker compose up -d
```

## Cek Log

```bash
sudo docker logs -f dicom-router
```

## Cek Port Listening

```bash
sudo ss -tulpn | grep -E '11112|8080|9000'
```

---

# Keamanan

Tambahkan file `.env` ke `.gitignore` agar kredensial SATUSEHAT tidak ikut terunggah ke GitHub.

Contoh `.gitignore`:

```gitignore
.env
incoming/
```
