import 'package:intl/intl.dart';

enum Category {
  courts('Sports courts', 'football'),
  salons('Salons', 'salon-cut'),
  gaming('Gaming', 'gaming-desk');

  const Category(this.label, this.photo);
  final String label;
  final String photo;
}

class Venue {
  const Venue({
    required this.id,
    required this.name,
    required this.area,
    required this.category,
    required this.service,
    required this.photos,
    required this.original,
    required this.price,
    required this.distance,
    required this.description,
    required this.facilities,
    required this.resources,
  });

  final String id, name, area, service, description;
  final Category category;
  final List<String> photos, facilities, resources;
  final int original, price;
  final double distance;
}

const venues = [
  Venue(
    id: 'clayline-tennis',
    name: 'Clayline Tennis Club',
    area: 'Kadri',
    category: Category.courts,
    service: 'Tennis court · 60 min',
    photos: ['tennis', 'clay-court'],
    original: 1500,
    price: 899,
    distance: 1.2,
    description: 'A quiet outdoor clay court in Kadri. Bring a doubles partner or make an evening of it with friends.',
    facilities: ['Floodlights', 'Changing rooms', 'Parking'],
    resources: ['Court 1', 'Court 2'],
  ),
  Venue(
    id: 'studio-fern',
    name: 'Studio Fern',
    area: 'Bejai',
    category: Category.salons,
    service: 'Cut and style · 45 min',
    photos: ['salon-cut', 'salon-wash'],
    original: 950,
    price: 620,
    distance: 2.1,
    description: 'A neighbourhood studio for haircuts and styling. Your appointment includes a consultation and wash.',
    facilities: ['Hair wash', 'Air conditioning'],
    resources: ['Stylist 1', 'Stylist 2'],
  ),
  Venue(
    id: 'after-hours-gaming',
    name: 'After Hours Gaming',
    area: 'Kadri',
    category: Category.gaming,
    service: 'Gaming station · 60 min',
    photos: ['gaming-desk', 'gaming-keys'],
    original: 600,
    price: 450,
    distance: 1.8,
    description: 'Book a gaming station with a high-refresh display and wired headphones.',
    facilities: ['High-refresh display', 'Headphones'],
    resources: ['Station 1', 'Station 2'],
  ),
  Venue(
    id: 'extra-time-turf',
    name: 'Extra Time Turf',
    area: 'Bejai',
    category: Category.courts,
    service: 'Five-a-side turf · 60 min',
    photos: ['football'],
    original: 1300,
    price: 1050,
    distance: 3.0,
    description:
        'A five-a-side turf for evening games with your regular group.',
    facilities: ['Floodlights', 'Water station'],
    resources: ['Pitch A'],
  ),
];

enum SlotState { available, held, booked }

class Opening {
  const Opening(this.hour, this.minute, this.state, this.price);
  final int hour, minute, price;
  final SlotState state;
  String get label =>
      '${hour % 12 == 0 ? 12 : hour % 12}:${minute.toString().padLeft(2, '0')} ${hour < 12 ? 'AM' : 'PM'}';
}

class PreviewBooking {
  const PreviewBooking(this.venue, this.date, this.resource, this.slot);
  final Venue venue;
  final DateTime date;
  final String resource;
  final Opening slot;
}

class PreviewReceipt {
  const PreviewReceipt(this.booking, this.method);

  final PreviewBooking booking;
  final String method;
}

String dateLabel(int day) =>
    DateFormat('EEE, d MMM').format(previewStart.add(Duration(days: day)));

final previewStart = DateTime(2026, 12, 4);

List<Opening> openings(Venue venue, int day, int resource) => [
  Opening(9, 0, SlotState.booked, venue.original),
  Opening(
    10,
    30,
    (day + resource).isEven ? SlotState.available : SlotState.held,
    venue.price,
  ),
  Opening(14, 0, SlotState.held, venue.original),
  Opening(16, 30, SlotState.available, venue.original),
  Opening(18, 0, SlotState.available, venue.price),
  Opening(
    19,
    30,
    (day + resource).isEven ? SlotState.booked : SlotState.available,
    venue.original,
  ),
];
