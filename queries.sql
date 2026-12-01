USE coworking_db;

-- 1. List rooms with their location and hourly price
SELECT r.room_id,r.room_name,r.room_type,l.location_name,l.city,r.capacity,r.price_per_hour
FROM rooms r JOIN locations l ON r.location_id=l.location_id;

-- 2. Rooms and amenities
SELECT r.room_name,GROUP_CONCAT(a.amenity_name SEPARATOR ', ') AS amenities
FROM rooms r LEFT JOIN room_amenities ra ON r.room_id=ra.room_id
LEFT JOIN amenities a ON ra.amenity_id=a.amenity_id
GROUP BY r.room_id,r.room_name;

-- 3. All bookings with customer and room details
SELECT b.booking_id,u.name AS customer,r.room_name,l.location_name,
b.booking_date,b.start_time,b.end_time,b.total_amount,b.booking_status
FROM bookings b JOIN users u ON b.user_id=u.user_id
JOIN rooms r ON b.room_id=r.room_id JOIN locations l ON r.location_id=l.location_id;

-- 4. Customer booking count
SELECT u.user_id,u.name,COUNT(b.booking_id) AS booking_count
FROM users u LEFT JOIN bookings b ON u.user_id=b.user_id
GROUP BY u.user_id,u.name;

-- 5. Revenue by location
SELECT l.location_name,SUM(p.amount) AS revenue
FROM payments p JOIN bookings b ON p.booking_id=b.booking_id
JOIN rooms r ON b.room_id=r.room_id JOIN locations l ON r.location_id=l.location_id
WHERE p.payment_status='Paid' GROUP BY l.location_id,l.location_name;

-- 6. Most booked rooms
SELECT r.room_name,COUNT(b.booking_id) AS bookings
FROM rooms r LEFT JOIN bookings b ON b.room_id=r.room_id
GROUP BY r.room_id,r.room_name ORDER BY bookings DESC;

-- 7. Find rooms with hourly rate below average
SELECT room_name,price_per_hour FROM rooms
WHERE price_per_hour < (SELECT AVG(price_per_hour) FROM rooms);

-- 8. Bookings for a chosen date
SELECT * FROM bookings WHERE booking_date='2026-12-01'
ORDER BY start_time;

-- 9. Current active bookings (not cancelled)
SELECT * FROM bookings WHERE booking_status IN ('Pending','Confirmed');

-- 10. Payments by status
SELECT payment_status,COUNT(*) AS payment_count,SUM(amount) AS total
FROM payments GROUP BY payment_status;

-- 11. Monthly revenue
SELECT YEAR(payment_date) AS year,MONTH(payment_date) AS month,SUM(amount) AS revenue
FROM payments WHERE payment_status='Paid'
GROUP BY YEAR(payment_date),MONTH(payment_date) ORDER BY year,month;

-- 12. Customers with no bookings
SELECT u.user_id,u.name,u.email FROM users u
LEFT JOIN bookings b ON u.user_id=b.user_id
WHERE u.role='customer' AND b.booking_id IS NULL;

-- 13. Cancelled booking list
SELECT b.booking_id,u.name,r.room_name,b.booking_date,b.total_amount
FROM bookings b JOIN users u ON b.user_id=u.user_id
JOIN rooms r ON b.room_id=r.room_id WHERE b.booking_status='Cancelled';

-- 14. Update a room price (example)
-- UPDATE rooms SET price_per_hour=900 WHERE room_id=1;

-- 15. Delete a room (only use for test room)
-- DELETE FROM rooms WHERE room_id=999;
