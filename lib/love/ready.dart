import 'package:flutter/foundation.dart';

import 'flowers.dart';

/// A bouquet one can simply take.
class Ready {
  const Ready(this.uz, this.ru, this.stems);
  final String uz, ru;
  final List<Stem> stems;

  /// Its picture.
  String get picture => 'assets/flowers/${readyBouquets.indexOf(this) + 1}.webp';
}

/// Their pictures are made from these, in this order: see tool/pictures.py.
const readyBouquets = [
  Ready('Qizil atirgullar', 'Красные розы', [(0, 0), (0, 0), (0, 0), (0, 0), (0, 0), (0, 0), (0, 0)]),
  Ready('Oq va qizil atirgul', 'Белые и красные розы', [(0, 0), (0, 2), (0, 2), (0, 0), (0, 0), (0, 2), (0, 2)]),
  Ready('Birgina atirgul', 'Одна роза', [(0, 0)]),
  Ready('Bahor lolalari', 'Весенние тюльпаны', [(1, 3), (1, 0), (1, 1), (1, 4), (1, 5)]),
  Ready('Dala gullari', 'Полевые цветы', [(2, 2), (13, 0), (9, 6), (13, 0), (9, 6), (2, 2), (2, 2)]),
  Ready('Quyosh', 'Солнышко', [(3, 3), (3, 3), (3, 3), (9, 6), (9, 6)]),
  Ready('Pushti pionlar', 'Розовые пионы', [(7, 1), (7, 7), (7, 7), (7, 1), (7, 1)]),
  Ready('Oq liliyalar', 'Белые лилии', [(6, 2), (6, 2), (6, 2)]),
  Ready('Sakura', 'Сакура', [(5, 1), (5, 1), (5, 2), (5, 1), (5, 1), (5, 2), (5, 1)]),
  Ready('Orxideyalar', 'Орхидеи', [(8, 5), (8, 2), (8, 1), (8, 2), (8, 5)]),
  Ready('Moychechaklar', 'Ромашки', [(2, 2), (2, 2), (2, 2), (2, 2), (2, 2), (2, 2), (2, 2)]),
  Ready('Lavanda va atirgul', 'Лаванда и розы', [(0, 1), (0, 2), (0, 2), (11, 5), (11, 5)]),
  Ready('Boychechaklar', 'Подснежники', [(12, 2), (12, 2), (12, 2)]),
  Ready('Kuz ranglari', 'Краски осени', [(15, 4), (17, 3), (17, 3), (15, 0), (15, 0), (16, 4), (16, 4)]),
  Ready('Gerberalar', 'Герберы', [(16, 1), (16, 3), (16, 4), (16, 0), (16, 2)]),
  Ready('Nargislar', 'Нарциссы', [(18, 2), (18, 3), (18, 3), (18, 2), (18, 2)]),
  Ready('Kapalakgullar', 'Анютины глазки', [(21, 5), (21, 3), (21, 6), (21, 2), (21, 1), (21, 5), (21, 3)]),
  Ready('Kallalar', 'Каллы', [(23, 2), (23, 2), (23, 2)]),
  Ready('Gortenziyalar', 'Гортензии', [(10, 6), (10, 1), (10, 5)]),
  Ready('Tropik bog‘', 'Тропический сад', [(24, 0), (25, 2), (25, 2), (28, 4), (28, 4)]),
  Ready('Momaqaymoqlar', 'Одуванчики', [(26, 2), (26, 2), (26, 2)]),
  Ready('Magnoliya', 'Магнолия', [(20, 1), (20, 1), (20, 1)]),
  Ready('Gulsafsar', 'Ирисы', [(19, 5), (19, 6), (19, 6), (19, 5), (19, 5)]),
  Ready('Paxta guldastasi', 'Хлопок', [(29, 2), (29, 2), (29, 2)]),
  Ready('Sumbullar', 'Гиацинты', [(22, 5), (22, 6), (22, 1)]),
  Ready('Chinnigullar', 'Гвоздики', [(14, 1), (14, 0), (14, 0), (14, 2), (14, 2)]),
  Ready('Qo‘ng‘iroqgullar', 'Колокольчики', [(27, 5), (27, 6), (27, 6)]),
  Ready('Qizg‘aldoqlar', 'Маки', [(13, 0), (13, 0), (13, 0), (13, 4), (13, 4)]),
];

/// The one that consists of these flowers, if there is any.
Ready? readyOf(List<Stem> stems) => readyBouquets.where((r) => listEquals(r.stems, stems)).firstOrNull;
