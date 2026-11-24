-- NugasSpot database schema v1.1 (MySQL)
-- Untuk instalasi baru. Database yang sudah berjalan tidak perlu dijalankan ulang;
-- tabel measurements di database lama disesuaikan lewat: node scripts/migrate-measurements.js
-- Perubahan v1.1 (setara migrasi pengukuran):
--   measurements: + noise_score, internet_score, validation_reason, is_simulated
--   measurements.validation_status: valid | rejected_distance | rejected_accuracy
--   measurements.gps_accuracy_m -> DECIMAL(7,1), distance_m -> DECIMAL(9,1)

CREATE TABLE IF NOT EXISTS users (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(100) NOT NULL,
  email VARCHAR(150) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('student','owner','admin') NOT NULL DEFAULT 'student',
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_users_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS places (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(150) NOT NULL,
  address VARCHAR(255) NOT NULL,
  description TEXT NULL,
  latitude DECIMAL(9,6) NOT NULL,
  longitude DECIMAL(9,6) NOT NULL,
  validation_radius_m SMALLINT UNSIGNED NOT NULL DEFAULT 100,
  open_time TIME NULL,
  close_time TIME NULL,
  verification_status ENUM('pending','verified','rejected') NOT NULL DEFAULT 'pending',
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_by BIGINT UNSIGNED NOT NULL,
  owner_id BIGINT UNSIGNED NULL,
  nugas_score DECIMAL(3,1) NULL,
  score_sample_count INT UNSIGNED NOT NULL DEFAULT 0,
  score_updated_at TIMESTAMP NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_places_location (latitude, longitude),
  KEY idx_places_name (name),
  KEY idx_places_verification (verification_status),
  CONSTRAINT fk_places_creator FOREIGN KEY (created_by) REFERENCES users (id),
  CONSTRAINT fk_places_owner FOREIGN KEY (owner_id) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS measurements (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id BIGINT UNSIGNED NOT NULL,
  place_id BIGINT UNSIGNED NOT NULL,
  noise_db DECIMAL(5,1) NOT NULL,
  noise_score DECIMAL(5,2) NULL,
  download_mbps DECIMAL(8,2) NULL,
  ping_ms DECIMAL(8,2) NULL,
  internet_score DECIMAL(5,2) NULL,
  latitude DECIMAL(9,6) NOT NULL,
  longitude DECIMAL(9,6) NOT NULL,
  gps_accuracy_m DECIMAL(7,1) NULL,
  distance_m DECIMAL(9,1) NOT NULL,
  validation_status ENUM('valid','rejected_distance','rejected_accuracy') NOT NULL,
  validation_reason VARCHAR(255) NULL,
  moderation_status ENUM('active','removed') NOT NULL DEFAULT 'active',
  is_simulated TINYINT(1) NOT NULL DEFAULT 0,
  device_info VARCHAR(100) NULL,
  measured_at DATETIME NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_measurements_place_time (place_id, measured_at),
  KEY idx_measurements_user (user_id),
  CONSTRAINT fk_measurements_user FOREIGN KEY (user_id) REFERENCES users (id),
  CONSTRAINT fk_measurements_place FOREIGN KEY (place_id) REFERENCES places (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS reports (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id BIGINT UNSIGNED NOT NULL,
  place_id BIGINT UNSIGNED NOT NULL,
  type ENUM('outlets','crowd') NOT NULL,
  value TINYINT UNSIGNED NOT NULL,
  note VARCHAR(255) NULL,
  latitude DECIMAL(9,6) NOT NULL,
  longitude DECIMAL(9,6) NOT NULL,
  distance_m DECIMAL(8,1) NOT NULL,
  validation_status ENUM('valid','out_of_radius') NOT NULL,
  moderation_status ENUM('active','removed') NOT NULL DEFAULT 'active',
  moderated_by BIGINT UNSIGNED NULL,
  moderated_at TIMESTAMP NULL,
  reported_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_reports_place_type (place_id, type, reported_at),
  KEY idx_reports_rate (user_id, place_id, reported_at),
  CONSTRAINT fk_reports_user FOREIGN KEY (user_id) REFERENCES users (id),
  CONSTRAINT fk_reports_place FOREIGN KEY (place_id) REFERENCES places (id) ON DELETE CASCADE,
  CONSTRAINT fk_reports_moderator FOREIGN KEY (moderated_by) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS favorites (
  user_id BIGINT UNSIGNED NOT NULL,
  place_id BIGINT UNSIGNED NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, place_id),
  CONSTRAINT fk_favorites_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_favorites_place FOREIGN KEY (place_id) REFERENCES places (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS place_claims (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  place_id BIGINT UNSIGNED NOT NULL,
  owner_user_id BIGINT UNSIGNED NOT NULL,
  evidence TEXT NOT NULL,
  status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  admin_note VARCHAR(255) NULL,
  reviewed_by BIGINT UNSIGNED NULL,
  reviewed_at TIMESTAMP NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_claims_status (status),
  KEY idx_claims_place (place_id),
  CONSTRAINT fk_claims_place FOREIGN KEY (place_id) REFERENCES places (id) ON DELETE CASCADE,
  CONSTRAINT fk_claims_owner FOREIGN KEY (owner_user_id) REFERENCES users (id),
  CONSTRAINT fk_claims_reviewer FOREIGN KEY (reviewed_by) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS place_photos (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  place_id BIGINT UNSIGNED NOT NULL,
  uploaded_by BIGINT UNSIGNED NOT NULL,
  file_path VARCHAR(255) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_photos_place (place_id),
  CONSTRAINT fk_photos_place FOREIGN KEY (place_id) REFERENCES places (id) ON DELETE CASCADE,
  CONSTRAINT fk_photos_user FOREIGN KEY (uploaded_by) REFERENCES users (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
