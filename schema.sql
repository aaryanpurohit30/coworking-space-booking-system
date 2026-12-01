CREATE DATABASE IF NOT EXISTS coworking_db;
USE coworking_db;

CREATE TABLE IF NOT EXISTS users (
  user_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  email VARCHAR(150) NOT NULL UNIQUE,
  phone VARCHAR(20),
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('customer','admin') NOT NULL DEFAULT 'customer',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS locations (
  location_id INT AUTO_INCREMENT PRIMARY KEY,
  location_name VARCHAR(100) NOT NULL,
  address VARCHAR(255) NOT NULL,
  city VARCHAR(80) NOT NULL,
  description TEXT
);

CREATE TABLE IF NOT EXISTS rooms (
  room_id INT AUTO_INCREMENT PRIMARY KEY,
  location_id INT NOT NULL,
  room_name VARCHAR(100) NOT NULL,
  room_type ENUM('Meeting Room','Private Office','Desk') NOT NULL,
  capacity INT NOT NULL CHECK (capacity > 0),
  price_per_hour DECIMAL(10,2) NOT NULL CHECK (price_per_hour >= 0),
  description TEXT,
  status ENUM('Available','Maintenance') NOT NULL DEFAULT 'Available',
  FOREIGN KEY (location_id) REFERENCES locations(location_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS amenities (
  amenity_id INT AUTO_INCREMENT PRIMARY KEY,
  amenity_name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS room_amenities (
  room_id INT NOT NULL,
  amenity_id INT NOT NULL,
  PRIMARY KEY (room_id, amenity_id),
  FOREIGN KEY (room_id) REFERENCES rooms(room_id) ON DELETE CASCADE,
  FOREIGN KEY (amenity_id) REFERENCES amenities(amenity_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS bookings (
  booking_id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  room_id INT NOT NULL,
  booking_date DATE NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  total_amount DECIMAL(10,2) NOT NULL,
  booking_status ENUM('Pending','Confirmed','Cancelled','Completed') NOT NULL DEFAULT 'Confirmed',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CHECK (end_time > start_time),
  FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
  FOREIGN KEY (room_id) REFERENCES rooms(room_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS payments (
  payment_id INT AUTO_INCREMENT PRIMARY KEY,
  booking_id INT NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  payment_method ENUM('UPI','Card','Cash','Other') NOT NULL DEFAULT 'UPI',
  payment_status ENUM('Pending','Paid','Failed','Refunded') NOT NULL DEFAULT 'Paid',
  payment_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (booking_id) REFERENCES bookings(booking_id) ON DELETE CASCADE
);

CREATE INDEX idx_rooms_location ON rooms(location_id);
CREATE INDEX idx_bookings_room_date_status ON bookings(room_id, booking_date, booking_status);
CREATE INDEX idx_bookings_user ON bookings(user_id);

INSERT INTO locations (location_name,address,city,description)
SELECT 'WorkNest Andheri','MIDC Road, Andheri East','Mumbai','Convenient coworking space in Andheri.'
WHERE NOT EXISTS (SELECT 1 FROM locations WHERE location_name='WorkNest Andheri');
INSERT INTO locations (location_name,address,city,description)
SELECT 'WorkNest Powai','Hiranandani Gardens, Powai','Mumbai','Modern workspace near Powai business district.'
WHERE NOT EXISTS (SELECT 1 FROM locations WHERE location_name='WorkNest Powai');

INSERT INTO amenities (amenity_name)
SELECT 'Wi-Fi' WHERE NOT EXISTS (SELECT 1 FROM amenities WHERE amenity_name='Wi-Fi');
INSERT INTO amenities (amenity_name)
SELECT 'Projector' WHERE NOT EXISTS (SELECT 1 FROM amenities WHERE amenity_name='Projector');
INSERT INTO amenities (amenity_name)
SELECT 'Air Conditioning' WHERE NOT EXISTS (SELECT 1 FROM amenities WHERE amenity_name='Air Conditioning');
INSERT INTO amenities (amenity_name)
SELECT 'Whiteboard' WHERE NOT EXISTS (SELECT 1 FROM amenities WHERE amenity_name='Whiteboard');
INSERT INTO amenities (amenity_name)
SELECT 'Coffee' WHERE NOT EXISTS (SELECT 1 FROM amenities WHERE amenity_name='Coffee');

INSERT INTO rooms (location_id,room_name,room_type,capacity,price_per_hour,description)
SELECT l.location_id,'Boardroom A','Meeting Room',8,800,'Meeting room with screen and conference table.'
FROM locations l WHERE l.location_name='WorkNest Andheri'
AND NOT EXISTS (SELECT 1 FROM rooms WHERE room_name='Boardroom A');
INSERT INTO rooms (location_id,room_name,room_type,capacity,price_per_hour,description)
SELECT l.location_id,'Focus Desk 1','Desk',1,150,'Dedicated desk for individual work.'
FROM locations l WHERE l.location_name='WorkNest Andheri'
AND NOT EXISTS (SELECT 1 FROM rooms WHERE room_name='Focus Desk 1');
INSERT INTO rooms (location_id,room_name,room_type,capacity,price_per_hour,description)
SELECT l.location_id,'Meeting Room B','Meeting Room',6,650,'Small meeting room suitable for team discussions.'
FROM locations l WHERE l.location_name='WorkNest Powai'
AND NOT EXISTS (SELECT 1 FROM rooms WHERE room_name='Meeting Room B');

INSERT INTO room_amenities (room_id,amenity_id)
SELECT r.room_id,a.amenity_id FROM rooms r JOIN amenities a ON a.amenity_name IN ('Wi-Fi','Projector','Air Conditioning')
WHERE r.room_name='Boardroom A'
AND NOT EXISTS (SELECT 1 FROM room_amenities ra WHERE ra.room_id=r.room_id AND ra.amenity_id=a.amenity_id);
INSERT INTO room_amenities (room_id,amenity_id)
SELECT r.room_id,a.amenity_id FROM rooms r JOIN amenities a ON a.amenity_name IN ('Wi-Fi','Coffee')
WHERE r.room_name='Focus Desk 1'
AND NOT EXISTS (SELECT 1 FROM room_amenities ra WHERE ra.room_id=r.room_id AND ra.amenity_id=a.amenity_id);
INSERT INTO room_amenities (room_id,amenity_id)
SELECT r.room_id,a.amenity_id FROM rooms r JOIN amenities a ON a.amenity_name IN ('Wi-Fi','Whiteboard','Air Conditioning')
WHERE r.room_name='Meeting Room B'
AND NOT EXISTS (SELECT 1 FROM room_amenities ra WHERE ra.room_id=r.room_id AND ra.amenity_id=a.amenity_id);
