/// Sample places, routes, train lines and timetables until the backend API is connected.
/// Places carry real coordinates and districts, so "where am I" and district search work.
/// Every name has an English and a Sinhala form so search works in both.
library;

class Name {
  const Name(this.en, this.si);

  final String en;
  final String si;

  String of(bool si) => si ? this.si : en;
}

class District {
  const District(this.id, this.name);

  final String id;
  final Name name;
}

/// A halt, station or town.
class Place {
  const Place(this.id, this.name, this.district, this.lat, this.lng, {this.station = false});

  final String id;
  final Name name;
  final String district;
  final double lat;
  final double lng;

  /// Has a railway station.
  final bool station;
}

/// A stop on a route and the minutes from the start of the route.
class Stop {
  const Stop(this.place, this.minutes);

  final String place;
  final int minutes;
}

class BusRoute {
  const BusRoute(this.number, this.stops, {required this.first, required this.last, required this.every});

  final String number;
  final List<Stop> stops;

  /// First and last departure from each end ("HH:MM") and minutes between buses.
  final String first;
  final String last;
  final int every;

  Place get from => placeById(stops.first.place);
  Place get to => placeById(stops.last.place);
  List<Place> get via => [for (final s in stops.sublist(1, stops.length - 1)) placeById(s.place)];

  String title(bool si) => '${from.name.of(si)} → ${to.name.of(si)}';
  bool serves(String placeId) => stops.any((s) => s.place == placeId);
}

/// A named train service: leaves the start of the line ([down] = true) or the far end at [time].
class TrainService {
  const TrainService(this.name, this.time, {this.down = true});

  final Name name;
  final String time;
  final bool down;
}

class TrainLine {
  const TrainLine(this.id, this.name, this.stops, this.services);

  final String id;
  final Name name;
  final List<Stop> stops;
  final List<TrainService> services;

  Place get from => placeById(stops.first.place);
  Place get to => placeById(stops.last.place);
  List<Place> get via => [for (final s in stops.sublist(1, stops.length - 1)) placeById(s.place)];

  String title(bool si) => '${from.name.of(si)} → ${to.name.of(si)}';
  bool serves(String placeId) => stops.any((s) => s.place == placeId);
}

const districts = [
  District('colombo', Name('Colombo district', 'කොළඹ දිස්ත්‍රික්කය')),
  District('gampaha', Name('Gampaha district', 'ගම්පහ දිස්ත්‍රික්කය')),
  District('kalutara', Name('Kalutara district', 'කළුතර දිස්ත්‍රික්කය')),
  District('kandy', Name('Kandy district', 'මහනුවර දිස්ත්‍රික්කය')),
  District('kurunegala', Name('Kurunegala district', 'කුරුණෑගල දිස්ත්‍රික්කය')),
  District('kegalle', Name('Kegalle district', 'කෑගල්ල දිස්ත්‍රික්කය')),
  District('galle', Name('Galle district', 'ගාල්ල දිස්ත්‍රික්කය')),
  District('matara', Name('Matara district', 'මාතර දිස්ත්‍රික්කය')),
];

const places = [
  Place('pettah', Name('Pettah', 'පිටකොටුව'), 'colombo', 6.9355, 79.8487),
  Place('fort', Name('Colombo Fort', 'කොළඹ කොටුව'), 'colombo', 6.9340, 79.8502, station: true),
  Place('maradana', Name('Maradana', 'මරදාන'), 'colombo', 6.9290, 79.8650, station: true),
  Place('kotahena', Name('Kotahena', 'කොටහේන'), 'colombo', 6.9480, 79.8620),
  Place('kollupitiya', Name('Kollupitiya', 'කොල්ලුපිටිය'), 'colombo', 6.9110, 79.8497, station: true),
  Place('townhall', Name('Town Hall', 'නගර ශාලාව'), 'colombo', 6.9160, 79.8640),
  Place('borella', Name('Borella', 'බොරැල්ල'), 'colombo', 6.9147, 79.8778),
  Place('cotta', Name('Cotta Road', 'කොට්ට පාර'), 'colombo', 6.9100, 79.8850, station: true),
  Place('narahenpita', Name('Narahenpita', 'නාරාහේන්පිට'), 'colombo', 6.8960, 79.8770, station: true),
  Place('wellawatte', Name('Wellawatte', 'වැල්ලවත්ත'), 'colombo', 6.8740, 79.8590, station: true),
  Place('kirulapone', Name('Kirulapone', 'කිරුළපන'), 'colombo', 6.8790, 79.8770),
  Place('nugegoda', Name('Nugegoda', 'නුගේගොඩ'), 'colombo', 6.8721, 79.8890, station: true),
  Place('dehiwala', Name('Dehiwala', 'දෙහිවල'), 'colombo', 6.8510, 79.8650, station: true),
  Place('mtlavinia', Name('Mount Lavinia', 'ගල්කිස්ස'), 'colombo', 6.8390, 79.8630, station: true),
  Place('maharagama', Name('Maharagama', 'මහරගම'), 'colombo', 6.8480, 79.9265, station: true),
  Place('kottawa', Name('Kottawa', 'කොට්ටාව'), 'colombo', 6.8410, 79.9650, station: true),
  Place('homagama', Name('Homagama', 'හෝමාගම'), 'colombo', 6.8440, 80.0030, station: true),
  Place('piliyandala', Name('Piliyandala', 'පිළියන්දල'), 'colombo', 6.8010, 79.9220),
  Place('kesbewa', Name('Kesbewa', 'කැස්බෑව'), 'colombo', 6.7950, 79.9400),
  Place('moratuwa', Name('Moratuwa', 'මොරටුව'), 'colombo', 6.7730, 79.8820, station: true),
  Place('battaramulla', Name('Battaramulla', 'බත්තරමුල්ල'), 'colombo', 6.9020, 79.9180),
  Place('malabe', Name('Malabe', 'මාලබේ'), 'colombo', 6.9060, 79.9580),
  Place('kaduwela', Name('Kaduwela', 'කඩුවෙල'), 'colombo', 6.9310, 79.9840),
  Place('avissawella', Name('Avissawella', 'අවිස්සාවේල්ල'), 'colombo', 6.9530, 80.2100, station: true),
  Place('kelaniya', Name('Kelaniya', 'කැලණිය'), 'gampaha', 6.9550, 79.9220, station: true),
  Place('kadawatha', Name('Kadawatha', 'කඩවත'), 'gampaha', 7.0010, 79.9530),
  Place('ragama', Name('Ragama', 'රාගම'), 'gampaha', 7.0280, 79.9180, station: true),
  Place('gampaha', Name('Gampaha', 'ගම්පහ'), 'gampaha', 7.0910, 79.9990, station: true),
  Place('negombo', Name('Negombo', 'මීගමුව'), 'gampaha', 7.2090, 79.8380, station: true),
  Place('nittambuwa', Name('Nittambuwa', 'නිට්ටඹුව'), 'gampaha', 7.1440, 80.0960),
  Place('panadura', Name('Panadura', 'පානදුර'), 'kalutara', 6.7130, 79.9040, station: true),
  Place('kalutara', Name('Kalutara', 'කළුතර'), 'kalutara', 6.5850, 79.9600, station: true),
  Place('horana', Name('Horana', 'හොරණ'), 'kalutara', 6.7150, 80.0620),
  Place('kegalle', Name('Kegalle', 'කෑගල්ල'), 'kegalle', 7.2510, 80.3460),
  Place('polgahawela', Name('Polgahawela', 'පොල්ගහවෙල'), 'kurunegala', 7.3330, 80.2990, station: true),
  Place('kurunegala', Name('Kurunegala', 'කුරුණෑගල'), 'kurunegala', 7.4860, 80.3650, station: true),
  Place('peradeniya', Name('Peradeniya', 'පේරාදෙණිය'), 'kandy', 7.2580, 80.5970, station: true),
  Place('kandy', Name('Kandy', 'මහනුවර'), 'kandy', 7.2906, 80.6337, station: true),
  Place('ambalangoda', Name('Ambalangoda', 'අම්බලන්ගොඩ'), 'galle', 6.2350, 80.0540, station: true),
  Place('galle', Name('Galle', 'ගාල්ල'), 'galle', 6.0330, 80.2170, station: true),
  Place('weligama', Name('Weligama', 'වැලිගම'), 'matara', 5.9740, 80.4290, station: true),
  Place('matara', Name('Matara', 'මාතර'), 'matara', 5.9480, 80.5350, station: true),
];

final _byId = {for (final p in places) p.id: p};

Place placeById(String id) => _byId[id]!;

District districtById(String id) => districts.firstWhere((d) => d.id == id);

const busRoutes = [
  BusRoute('138', [
    Stop('pettah', 0), Stop('townhall', 12), Stop('kirulapone', 26), Stop('nugegoda', 34),
    Stop('maharagama', 46), Stop('kottawa', 58),
  ], first: '05:00', last: '21:30', every: 10),
  BusRoute('120', [
    Stop('pettah', 0), Stop('kirulapone', 25), Stop('piliyandala', 50), Stop('kesbewa', 60), Stop('horana', 95),
  ], first: '05:15', last: '20:30', every: 20),
  BusRoute('176', [
    Stop('kotahena', 0), Stop('maradana', 12), Stop('borella', 22), Stop('narahenpita', 32), Stop('nugegoda', 45),
  ], first: '05:30', last: '20:00', every: 15),
  BusRoute('100', [
    Stop('pettah', 0), Stop('kollupitiya', 14), Stop('wellawatte', 26), Stop('dehiwala', 34),
    Stop('mtlavinia', 40), Stop('moratuwa', 55), Stop('panadura', 70),
  ], first: '04:45', last: '22:00', every: 10),
  BusRoute('177', [
    Stop('kollupitiya', 0), Stop('borella', 15), Stop('battaramulla', 32), Stop('malabe', 45), Stop('kaduwela', 55),
  ], first: '05:30', last: '21:00', every: 15),
  BusRoute('122', [
    Stop('pettah', 0), Stop('borella', 15), Stop('battaramulla', 35), Stop('kaduwela', 55),
    Stop('avissawella', 120),
  ], first: '05:00', last: '19:30', every: 30),
  BusRoute('1', [
    Stop('pettah', 0), Stop('kelaniya', 20), Stop('kadawatha', 40), Stop('nittambuwa', 75),
    Stop('kegalle', 140), Stop('kandy', 210),
  ], first: '04:30', last: '20:00', every: 30),
  BusRoute('2', [
    Stop('pettah', 0), Stop('wellawatte', 25), Stop('moratuwa', 55), Stop('panadura', 70),
    Stop('kalutara', 100), Stop('ambalangoda', 160), Stop('galle', 195), Stop('matara', 260),
  ], first: '04:00', last: '19:00', every: 30),
  BusRoute('5', [
    Stop('pettah', 0), Stop('kelaniya', 20), Stop('kadawatha', 40), Stop('nittambuwa', 75),
    Stop('polgahawela', 140), Stop('kurunegala', 180),
  ], first: '04:30', last: '19:30', every: 30),
  BusRoute('240', [
    Stop('pettah', 0), Stop('kelaniya', 25), Stop('ragama', 45), Stop('negombo', 90),
  ], first: '05:00', last: '20:30', every: 20),
  BusRoute('190', [
    Stop('pettah', 0), Stop('borella', 15), Stop('battaramulla', 35), Stop('malabe', 50), Stop('homagama', 85),
  ], first: '05:30', last: '20:00', every: 20),
];

const trainLines = [
  TrainLine('kv', Name('Kelani Valley line', 'කැලණිවැලි මාර්ගය'), [
    Stop('maradana', 0), Stop('cotta', 8), Stop('narahenpita', 14), Stop('nugegoda', 24),
    Stop('maharagama', 34), Stop('kottawa', 42), Stop('homagama', 52), Stop('avissawella', 115),
  ], [
    TrainService(Name('Office train', 'කාර්යාල දුම්රිය'), '05:20', down: false),
    TrainService(Name('Office train', 'කාර්යාල දුම්රිය'), '06:10', down: false),
    TrainService(Name('Slow train', 'සාමාන්‍ය දුම්රිය'), '08:30'),
    TrainService(Name('Slow train', 'සාමාන්‍ය දුම්රිය'), '10:20', down: false),
    TrainService(Name('Slow train', 'සාමාන්‍ය දුම්රිය'), '13:05'),
    TrainService(Name('Slow train', 'සාමාන්‍ය දුම්රිය'), '15:40', down: false),
    TrainService(Name('Office train', 'කාර්යාල දුම්රිය'), '16:35'),
    TrainService(Name('Office train', 'කාර්යාල දුම්රිය'), '17:25'),
  ]),
  TrainLine('main', Name('Main line', 'ප්‍රධාන මාර්ගය'), [
    Stop('fort', 0), Stop('maradana', 5), Stop('kelaniya', 15), Stop('ragama', 28), Stop('gampaha', 42),
    Stop('polgahawela', 100), Stop('peradeniya', 150), Stop('kandy', 160),
  ], [
    TrainService(Name('Udarata Menike', 'උඩරට මැණිකේ'), '05:55'),
    TrainService(Name('Intercity', 'අන්තර් නගර'), '06:55'),
    TrainService(Name('Podi Menike', 'පොඩි මැණිකේ'), '08:30'),
    TrainService(Name('Intercity', 'අන්තර් නගර'), '15:35'),
    TrainService(Name('Intercity', 'අන්තර් නගර'), '06:15', down: false),
    TrainService(Name('Express', 'සීඝ්‍රගාමී'), '10:00', down: false),
    TrainService(Name('Intercity', 'අන්තර් නගර'), '15:00', down: false),
    TrainService(Name('Express', 'සීඝ්‍රගාමී'), '17:30', down: false),
  ]),
  TrainLine('coast', Name('Coast line', 'මුහුදුබඩ මාර්ගය'), [
    Stop('fort', 0), Stop('kollupitiya', 8), Stop('wellawatte', 15), Stop('dehiwala', 22), Stop('mtlavinia', 26),
    Stop('moratuwa', 38), Stop('panadura', 50), Stop('kalutara', 72), Stop('ambalangoda', 125),
    Stop('galle', 160), Stop('weligama', 195), Stop('matara', 220),
  ], [
    TrainService(Name('Galu Kumari', 'ගාලු කුමාරි'), '06:55'),
    TrainService(Name('Sagarika', 'සාගරිකා'), '10:30'),
    TrainService(Name('Ruhunu Kumari', 'රුහුණු කුමාරි'), '15:50'),
    TrainService(Name('Express', 'සීඝ්‍රගාමී'), '17:15'),
    TrainService(Name('Ruhunu Kumari', 'රුහුණු කුමාරි'), '05:30', down: false),
    TrainService(Name('Sagarika', 'සාගරිකා'), '06:15', down: false),
    TrainService(Name('Express', 'සීඝ්‍රගාමී'), '09:30', down: false),
    TrainService(Name('Galu Kumari', 'ගාලු කුමාරි'), '14:40', down: false),
  ]),
  TrainLine('puttalam', Name('Puttalam line', 'පුත්තලම මාර්ගය'), [
    Stop('fort', 0), Stop('maradana', 5), Stop('ragama', 28), Stop('negombo', 65),
  ], [
    TrainService(Name('Office train', 'කාර්යාල දුම්රිය'), '05:45', down: false),
    TrainService(Name('Slow train', 'සාමාන්‍ය දුම්රිය'), '09:10'),
    TrainService(Name('Office train', 'කාර්යාල දුම්රිය'), '17:05'),
  ]),
];
