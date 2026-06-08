# SATUSEHAT DICOM Router Deployment

Panduan instalasi SATUSEHAT DICOM Router menggunakan Docker pada CentOS, AlmaLinux, atau Rocky Linux.

## Sumber Referensi

Implementasi pada repository ini mengacu pada dokumentasi resmi SATUSEHAT Platform untuk integrasi DICOM Router serta proyek pendukung DICOM Mover yang digunakan untuk otomatisasi pengiriman studi DICOM dari PACS/DCM4CHEE ke DICOM Router.

### SATUSEHAT DICOM Router

Dokumentasi resmi DICOM Router SATUSEHAT oleh Digital Transformation Office (DTO) Kementerian Kesehatan Republik Indonesia:

* [Instalasi DICOM Router SATUSEHAT](https://satusehat.kemkes.go.id/platform/docs/id/dicom-system/install-dicom/)
* [Setup DICOM Router Menggunakan Docker](https://satusehat.kemkes.go.id/platform/docs/id/dicom-system/docker-dicom/)
* [Arsitektur DICOM Router SATUSEHAT](https://satusehat.kemkes.go.id/platform/docs/id/dicom-system/architecture/)
* [Dokumentasi Sistem DICOM SATUSEHAT](https://satusehat.kemkes.go.id/platform/docs/id/dicom-system/)

Dokumentasi tersebut menjelaskan proses instalasi, konfigurasi, arsitektur, dan alur pengiriman data radiologi melalui DICOM Router menuju ekosistem SATUSEHAT.

### DICOM Mover

Repository DICOM Mover yang digunakan pada panduan ini:

* [DICOM Mover Repository](https://git.simpel.web.id/pub/dicom-mover/?utm_source=chatgpt.com)

DICOM Mover dikembangkan untuk membantu proses pengambilan daftar pemeriksaan dari database SIMRS dan melakukan pengiriman studi DICOM dari PACS/DCM4CHEE menuju DICOM Router secara otomatis.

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
## 3.4 acn_last.txt

Buat file:

```bash
nano acn_last.txt
```

Isi:

```text
26051900001
```

Alternatif:

```bash
echo "26051900001" > acn_last.txt
```

File ini digunakan oleh service `dicom-mover` sebagai penanda ACN terakhir yang telah diproses.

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


# Lampiran (Opsional) - Modifikasi query.sql pada DICOM Mover

Secara default, container `dicom-mover` menyimpan file query SQL di dalam container pada lokasi:

```bash
/app/query.sql
```

Untuk melihat isi query yang sedang digunakan:

```bash
docker exec -it dicom-mover bash

cd /app

cat query.sql
```

Contoh query bawaan:

```sql
SELECT sr.refId
FROM service_request sr
JOIN layanan.tindakan_medis tm ON sr.refId = tm.ID
WHERE tm.TANGGAL >= ':START_DATE'
  AND tm.TANGGAL < CONCAT(CURDATE(), ' 00:00:00')
  AND tm.STATUS = 1
  AND sr.refId > ':LAST_ACN'
  AND sr.identifier LIKE '%ACSN%'
  AND NOT sr.id IS NULL
ORDER BY sr.refId ASC
LIMIT :LIMIT;
```

## Keterangan Parameter

Parameter berikut akan diganti otomatis oleh aplikasi saat runtime:

| Parameter     | Keterangan                                       |
| ------------- | ------------------------------------------------ |
| `:START_DATE` | Tanggal awal pencarian dari file `.env`          |
| `:LAST_ACN`   | Nomor ACN terakhir yang telah diproses           |
| `:LIMIT`      | Jumlah maksimal data yang diproses setiap siklus |

---

## Edit Query Langsung di Container

Masuk ke container:

```bash
docker exec -it dicom-mover bash
```

Lihat isi query:

```bash
cat /app/query.sql
```

> **Catatan**
>
> Image `dicom-mover` tidak menyediakan editor seperti `nano` atau `vim`, sehingga file `query.sql` tidak dapat diedit langsung dari dalam container.

Untuk mengubah query, gunakan salah satu metode berikut.

### Metode 1 (Disarankan) - Mount query.sql dari Host

Buat file `query.sql` di server host:

```bash
nano query.sql
```

Tambahkan volume pada service `dicom-mover`:

```yaml
dicom-mover:
  image: git.simpel.web.id:5050/pub/dicom-mover/dicom-mover:1.0.0

  volumes:
    - ./acn_last.txt:/app/acn_last.txt
    - ./logs:/app/logs
    - ./query.sql:/app/query.sql
```

Kemudian restart container:

```bash
docker compose down
docker compose up -d
```

Verifikasi:

```bash
docker exec -it dicom-mover cat /app/query.sql
```

### Metode 2 - Menyalin File ke Container

Edit file di host:

```bash
nano query.sql
```

Kemudian salin ke container:

```bash
docker cp query.sql dicom-mover:/app/query.sql
```

Restart container:

```bash
docker restart dicom-mover
```

Verifikasi:

```bash
docker exec -it dicom-mover cat /app/query.sql
```


---

## Contoh Query 4 Hari Terakhir

Jika ingin membatasi pencarian hanya 4 hari terakhir:

```sql
SELECT sr.refId
FROM service_request sr
JOIN layanan.tindakan_medis tm ON sr.refId = tm.ID
WHERE tm.TANGGAL >= ':START_DATE'
  AND tm.TANGGAL < STR_TO_DATE(
        CONCAT(
            DATE_SUB(CURDATE(), INTERVAL 4 DAY),
            ' 00:00:00'
        ),
        '%Y-%m-%d %H:%i:%s'
      )
  AND tm.STATUS = 1
  AND sr.refId > ':LAST_ACN'
  AND sr.identifier LIKE '%ACSN%'
  AND NOT sr.id IS NULL
ORDER BY sr.refId ASC
LIMIT :LIMIT;
```

---

## Menyimpan Query di Host (Disarankan)

Perubahan yang dilakukan langsung di dalam container akan hilang apabila image diperbarui atau container dibuat ulang.

Agar query tetap tersimpan, buat file `query.sql` di server:

```bash
nano query.sql
```

Kemudian tambahkan volume pada service `dicom-mover`:

```yaml
dicom-mover:
  image: git.simpel.web.id:5050/pub/dicom-mover/dicom-mover:1.0.0

  volumes:
    - ./acn_last.txt:/app/acn_last.txt
    - ./logs:/app/logs
    - ./query.sql:/app/query.sql
```

Setelah itu jalankan ulang:

```bash
docker compose down
docker compose up -d
```

Dengan metode ini, setiap perubahan pada `query.sql` akan tetap tersimpan meskipun container diperbarui atau dibuat ulang.

---

## Verifikasi Query yang Digunakan

Masuk ke container:

```bash
docker exec -it dicom-mover bash
```

Periksa isi file:

```bash
cat /app/query.sql
```

Pastikan query yang tampil sesuai dengan file yang ada di host server.

## Acknowledgements

This project would not be possible without the following upstream projects:

- SATUSEHAT DICOM Router  
  Source: DTO (Digital Transformation Office), Ministry of Health Republic of Indonesia  
  https://satusehat.kemkes.go.id/platform/docs/id/dicom-system/install-dicom/

- DICOM Mover  
  Source: SIMpel Development Team, Ministry of Health Republic of Indonesia  
  https://git.simpel.web.id/pub/dicom-mover/
