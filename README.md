# SATUSEHAT DICOM Router Deployment

Panduan instalasi SATUSEHAT DICOM Router menggunakan Docker pada CentOS, AlmaLinux, atau Rocky Linux.

## Arsitektur

Deployment ini terdiri dari tiga container:

| Container    | Fungsi                                                  |
| ------------ | ------------------------------------------------------- |
| dicom-router | Router DICOM SATUSEHAT                                  |
| dicom-mover  | Mengirim studi DICOM dari PACS/DCM4CHEE ke DICOM Router |
| portainer    | Monitoring dan manajemen container Docker               |

---

# Prasyarat

* CentOS 9 Stream / AlmaLinux 9 / Rocky Linux 9
* Akses root atau sudo
* Kredensial SATUSEHAT
* PACS/DCM4CHEE yang dapat diakses dari server
* Firewall dapat membuka port yang dibutuhkan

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
├── router.conf
├── .env
├── acn_last.txt
├── logs/
└── .gitignore
```

---

# 3. Membuat File Konfigurasi

## 3.1 docker-compose.yml

Buat file:

```bash
nano docker-compose.yml
```

Isi file:

```yaml
version: '3.8'

services:
  dicom:
    image: registry.dto.kemkes.go.id/pub/dicom-router:latest
    container_name: dicom-router
    restart: always

    ports:
      - "11112:11112"
      - "8080:8080"

    volumes:
      - ./router.conf:/app/router.conf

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

  dicom-mover:
    image: git.simpel.web.id:5050/pub/dicom-mover/dicom-mover:1.0.0
    container_name: dicom-mover
    restart: unless-stopped

    env_file:
      - .env

    volumes:
      - ./acn_last.txt:/app/acn_last.txt
      - ./logs:/app/logs

    network_mode: bridge

volumes:
  portainer_data:

networks:
  dicom-network:
    driver: bridge
```

---

## 3.2 .env

Buat file:

```bash
nano .env
```

Isi file:

```env
# ================================
# KONFIGURASI DATABASE MYSQL
# ================================
DB_HOST="192.168.137.2"
DB_PORT="3306"
DB_NAME="kemkes-ihs"
DB_USER="dicom-router"
DB_PASS="secret"

START_DATE="2026-01-01 00:00:00"
LAST_FILE="acn_last.txt"

# ================================
# KONFIGURASI DCM4CHEE / PACS
# ================================
SRC_AE="DCM4CHEE"
SRC_HOST="192.168.12.44"
SRC_PORT="11112"
DEST_AE="DCMROUTER"

# ================================
# QUERY FILE AND LIMIT
# ================================
SQL_FILE=query.sql
QUERY_LIMIT=10

DRY_RUN=false
RETRY_MAX=3
SLEEP_BETWEEN=5
LOG_ENABLED=false
LOG_DIR=/app/logs
```

Keterangan:

| Parameter   | Keterangan                         |
| ----------- | ---------------------------------- |
| DB_HOST     | IP Database SIMGOS                 |
| DB_NAME     | Database Integrasi SATUSEHAT       |
| SRC_AE      | AE Title PACS/DCM4CHEE             |
| SRC_HOST    | IP PACS/DCM4CHEE                   |
| DEST_AE     | AE Title DICOM Router              |
| QUERY_LIMIT | Jumlah data diproses setiap siklus |

---

## 3.3 router.conf

Buat file:

```bash
nano router.conf
```

Isi file:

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
client_key = {secret}
secret_key = {secret}
calling_ae_title = DCM4CHEE

[satusehat.microdicom]
organization_id = ORG_ID
client_key = {secret}
secret_key = {secret}
calling_ae_title = MICRODICOM

[satusehat.dicomsend]
organization_id = ORG_ID
client_key = {secret}
secret_key = {secret}
calling_ae_title = DCMSEND
```

Sesuaikan:

* `organization_id`
* `client_key`
* `secret_key`
* `webhook_url`

sesuai kredensial dan URL SIMGOS masing-masing.

---

# 4. Menjalankan Container

Jalankan seluruh service:

```bash
docker compose up -d
```

Verifikasi:

```bash
docker ps
```

Contoh hasil:

```text
CONTAINER ID   NAMES
xxxxxxxxxxxx   dicom-router
xxxxxxxxxxxx   dicom-mover
xxxxxxxxxxxx   portainer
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

Akses melalui browser:

```text
http://IP_SERVER:9000
```

Langkah pertama:

1. Buat akun administrator.
2. Pilih Docker Environment.
3. Hubungkan ke Docker lokal.
4. Monitoring container:

   * dicom-router
   * dicom-mover

---

# 7. Verifikasi Service

Cek status container:

```bash
docker ps
```

Cek log DICOM Router:

```bash
docker logs -f dicom-router
```

Cek log DICOM Mover:

```bash
docker logs -f dicom-mover
```

Cek port yang aktif:

```bash
ss -tulpn | grep -E '11112|8080|9000'
```

---

# Restart Policy

| Container    | Restart Policy |
| ------------ | -------------- |
| dicom-router | always         |
| portainer    | always         |
| dicom-mover  | unless-stopped |

Penjelasan:

* `always` → otomatis hidup kembali setelah reboot server atau crash.
* `unless-stopped` → otomatis hidup kembali kecuali sebelumnya dihentikan secara manual oleh administrator.

---

# Update Container

Pull image terbaru:

```bash
docker compose pull
```

Restart service:

```bash
docker compose up -d
```

---

# Troubleshooting

### Melihat seluruh container

```bash
docker ps -a
```

### Restart seluruh service

```bash
docker compose restart
```

### Menghentikan seluruh service

```bash
docker compose down
```

### Melihat log realtime

```bash
docker logs -f dicom-router
docker logs -f dicom-mover
```

---

# Keamanan

Tambahkan file berikut ke `.gitignore`:

```gitignore
.env
logs/*
acn_last.txt
```

Jangan pernah mengunggah:

* Client Key SATUSEHAT
* Secret Key SATUSEHAT
* Password Database
* File log produksi

ke repository publik.
