/// Sample routes, places and trains until the backend API is connected.
/// Every name has an English and a Sinhala form so search works in both.
library;

class Name {
  const Name(this.en, this.si);

  final String en;
  final String si;

  String of(bool si) => si ? this.si : en;
}

class BusRoute {
  const BusRoute(this.number, this.from, this.to, this.via);

  final String number;
  final Name from;
  final Name to;
  final List<Name> via;

  String title(bool si) => '${from.of(si)} → ${to.of(si)}';
}

class TrainLine {
  const TrainLine(this.id, this.name, this.from, this.to, this.via);

  final String id;
  final Name name;
  final Name from;
  final Name to;
  final List<Name> via;

  String title(bool si) => '${from.of(si)} → ${to.of(si)}';
}

/// A halt, station or well-known place.
class Place {
  const Place(this.name, {this.station = false});

  final Name name;
  final bool station;
}

const pettah = Name('Pettah', 'පිටකොටුව');
const fort = Name('Colombo Fort', 'කොළඹ කොටුව');
const maradana = Name('Maradana', 'මරදාන');
const nugegoda = Name('Nugegoda', 'නුගේගොඩ');
const maharagama = Name('Maharagama', 'මහරගම');
const kottawa = Name('Kottawa', 'කොට්ටාව');
const townHall = Name('Town Hall', 'නගර ශාලාව');
const borella = Name('Borella', 'බොරැල්ල');
const kirulapone = Name('Kirulapone', 'කිරුළපන');
const dehiwala = Name('Dehiwala', 'දෙහිවල');
const mountLavinia = Name('Mount Lavinia', 'ගල්කිස්ස');
const moratuwa = Name('Moratuwa', 'මොරටුව');
const panadura = Name('Panadura', 'පානදුර');
const kesbewa = Name('Kesbewa', 'කැස්බෑව');
const piliyandala = Name('Piliyandala', 'පිළියන්දල');
const horana = Name('Horana', 'හොරණ');
const kotahena = Name('Kotahena', 'කොටහේන');
const kandy = Name('Kandy', 'මහනුවර');
const kadawatha = Name('Kadawatha', 'කඩවත');
const kelaniya = Name('Kelaniya', 'කැලණිය');
const homagama = Name('Homagama', 'හෝමාගම');
const avissawella = Name('Avissawella', 'අවිස්සාවේල්ල');
const galle = Name('Galle', 'ගාල්ල');
const matara = Name('Matara', 'මාතර');
const kalutara = Name('Kalutara', 'කළුතර');
const ragama = Name('Ragama', 'රාගම');
const gampaha = Name('Gampaha', 'ගම්පහ');
const polgahawela = Name('Polgahawela', 'පොල්ගහවෙල');
const cotta = Name('Cotta Road', 'කොට්ට පාර');
const narahenpita = Name('Narahenpita', 'නාරාහේන්පිට');
const malabe = Name('Malabe', 'මාලබේ');
const kaduwela = Name('Kaduwela', 'කඩුවෙල');
const wellawatte = Name('Wellawatte', 'වැල්ලවත්ත');
const kollupitiya = Name('Kollupitiya', 'කොල්ලුපිටිය');

const busRoutes = [
  BusRoute('138', pettah, kottawa, [townHall, kirulapone, nugegoda, maharagama]),
  BusRoute('120', pettah, horana, [wellawatte, dehiwala, kesbewa, piliyandala]),
  BusRoute('176', kotahena, nugegoda, [maradana, borella, narahenpita]),
  BusRoute('100', pettah, panadura, [wellawatte, dehiwala, mountLavinia, moratuwa]),
  BusRoute('400', pettah, galle, [panadura, kalutara]),
  BusRoute('1', pettah, kandy, [kelaniya, kadawatha]),
  BusRoute('122', pettah, avissawella, [borella, kaduwela, homagama]),
  BusRoute('177', kollupitiya, kaduwela, [borella, malabe]),
];

const trainLines = [
  TrainLine('kv', Name('Kelani Valley line', 'කැලණිවැලි මාර්ගය'), maradana, avissawella,
      [cotta, nugegoda, maharagama, homagama]),
  TrainLine('main', Name('Main line', 'ප්‍රධාන මාර්ගය'), fort, kandy, [maradana, ragama, gampaha, polgahawela]),
  TrainLine('coast', Name('Coast line', 'මුහුදුබඩ මාර්ගය'), fort, matara,
      [wellawatte, dehiwala, mountLavinia, moratuwa, panadura, kalutara, galle]),
];

/// Every place named on a route or line, without repeats.
List<Place> get allPlaces {
  final seen = <String>{};
  final out = <Place>[];
  void add(Name n, {bool station = false}) {
    if (seen.add(n.en)) out.add(Place(n, station: station));
  }

  for (final l in trainLines) {
    for (final n in [l.from, ...l.via, l.to]) {
      add(n, station: true);
    }
  }
  for (final r in busRoutes) {
    for (final n in [r.from, ...r.via, r.to]) {
      add(n);
    }
  }
  return out;
}

bool routeServes(BusRoute r, Name place) => [r.from, ...r.via, r.to].any((n) => n.en == place.en);

bool lineServes(TrainLine l, Name place) => [l.from, ...l.via, l.to].any((n) => n.en == place.en);
