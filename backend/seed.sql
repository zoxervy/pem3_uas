-- Data demo. Password: admin123 (admin), waitress123 (rina, budi), kasir123 (sari). GANTI sebelum dipakai sungguhan.
SET NAMES utf8mb4;

INSERT INTO users (nama, username, password, role, no_hp, aktif, created_at, updated_at) VALUES
  ('Administrator', 'admin', '$2y$10$c0N85l4eoe2yWf4GMr0X6OSDxosQ2u4p4xU3am6RtV7nRupyk7Ylu', 'admin', NULL, 1, NOW(), NOW()),
  ('Rina', 'rina', '$2y$10$P2A2CFD0UGSQbuAYAZtNru1Wq9SGI4Cvn7HYmRzXOF0d9jAPyqMre', 'waitress', '081200000001', 1, NOW(), NOW()),
  ('Budi', 'budi', '$2y$10$pUfG1NqM/nAKPPUuHH4PX.s5d8bcmq2kaqiVXUHepFCEA.eW5W0G.', 'waitress', '081200000002', 1, NOW(), NOW()),
  ('Sari', 'sari', '$2y$10$u4ieI3ro0a0cghqIuEXMKe9ZV9K3nzhmtp.QwSIwlf48U4ckwA9X.', 'kasir', '081200000003', 1, NOW(), NOW());

INSERT INTO kategori (id, nama_kategori) VALUES (1, 'Kopi'), (2, 'Non-Kopi'), (3, 'Makanan Ringan');

INSERT INTO menu (kategori_id, nama_menu, harga, deskripsi) VALUES
  (1, 'Espresso', 18000, 'Single shot espresso'),
  (1, 'Americano', 22000, 'Espresso dengan air panas'),
  (1, 'Cappuccino', 28000, 'Espresso, susu, dan busa susu tebal'),
  (1, 'Kopi Susu Gula Aren', 25000, 'Es kopi susu dengan gula aren'),
  (2, 'Matcha Latte', 28000, NULL),
  (2, 'Coklat Panas', 24000, NULL),
  (2, 'Teh Tarik', 18000, NULL),
  (2, 'Air Mineral', 6000, NULL),
  (3, 'Croissant', 22000, NULL),
  (3, 'Kentang Goreng', 20000, NULL);

-- 3 meja; kode_qr = isi QR yang ditempel di meja
INSERT INTO meja (nomor_meja, kapasitas, kode_qr) VALUES
  ('1', 4, 'j1M7I0WKsQAISxDobmsGOHmiHhQ83YBl'),
  ('2', 4, 'f1mWyLdVbhaiO22jKg6pJj3Wn1kQa436'),
  ('3', 6, 'gFpri79QRaMRhPbeuTCAki9m4ap7KIQ6');
