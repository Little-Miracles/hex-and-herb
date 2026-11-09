import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

bool _listEq<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// One ingredient of a recipe.
@immutable
class RecipeIngredient {
  const RecipeIngredient({required this.id, required this.name});

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) =>
      RecipeIngredient(
        id: json['id'].toString(),
        name: json['name'].toString(),
      );

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  @override
  bool operator ==(Object other) =>
      other is RecipeIngredient && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// A heading with its ingredients ("From Baba Yaga:" ...).
@immutable
class RecipeGroup {
  const RecipeGroup({
    required this.source,
    required this.heading,
    required this.ingredients,
  });

  factory RecipeGroup.fromJson(Map<String, dynamic> json) => RecipeGroup(
        source: json['source'].toString(),
        heading: json['heading'].toString(),
        ingredients: [
          for (final i in (json['ingredients'] as List))
            RecipeIngredient.fromJson(i as Map<String, dynamic>),
        ],
      );

  final String source;
  final String heading;
  final List<RecipeIngredient> ingredients;

  Map<String, dynamic> toJson() => {
        'source': source,
        'heading': heading,
        'ingredients': [for (final i in ingredients) i.toJson()],
      };

  @override
  bool operator ==(Object other) =>
      other is RecipeGroup &&
      other.source == source &&
      other.heading == heading &&
      _listEq(other.ingredients, ingredients);

  @override
  int get hashCode => Object.hash(source, heading, Object.hashAll(ingredients));
}

/// A recipe as stored in assets/data/recipes.json.
@immutable
class RecipeDef {
  const RecipeDef({
    required this.id,
    required this.title,
    required this.separator,
    required this.card,
    required this.groups,
  });

  factory RecipeDef.fromJson(Map<String, dynamic> json) => RecipeDef(
        id: json['id'].toString(),
        title: json['title'].toString(),
        separator: (json['separator'] ?? ' · ').toString(),
        card: (json['card'] ?? '').toString(),
        groups: [
          for (final g in (json['groups'] as List))
            RecipeGroup.fromJson(g as Map<String, dynamic>),
        ],
      );

  final String id;
  final String title;
  final String separator;

  /// Reserved for the full recipe card.
  final String card;
  final List<RecipeGroup> groups;

  /// All ingredients, in file order.
  List<RecipeIngredient> get allIngredients =>
      [for (final g in groups) ...g.ingredients];

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'separator': separator,
        'groups': [for (final g in groups) g.toJson()],
        'card': card,
      };

  @override
  bool operator ==(Object other) =>
      other is RecipeDef &&
      other.id == id &&
      other.title == title &&
      other.separator == separator &&
      other.card == card &&
      _listEq(other.groups, groups);

  @override
  int get hashCode =>
      Object.hash(id, title, separator, card, Object.hashAll(groups));
}

enum RecipeLineKind { title, heading, items }

/// One line the recipe page writes.
@immutable
class RecipeLine {
  const RecipeLine(this.kind, this.text);

  final RecipeLineKind kind;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is RecipeLine && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, text);
}

/// The lines in writing order: title, then heading + items for each group.
List<RecipeLine> recipeLines(RecipeDef def) {
  return [
    RecipeLine(RecipeLineKind.title, def.title),
    for (final g in def.groups) ...[
      RecipeLine(RecipeLineKind.heading, g.heading),
      RecipeLine(
        RecipeLineKind.items,
        g.ingredients.map((i) => i.name).join(def.separator),
      ),
    ],
  ];
}

/// Loads the recipes once. Never throws; on a problem it stays empty.
class RecipeData {
  RecipeData._();

  static final RecipeData instance = RecipeData._();

  Map<String, RecipeDef> _recipes = {};
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final json = jsonDecode(
              await rootBundle.loadString('assets/data/recipes.json'))
          as Map<String, dynamic>;
      _recipes = {
        for (final r in (json['recipes'] as List))
          (r as Map<String, dynamic>)['id'].toString():
              RecipeDef.fromJson(r),
      };
      _loaded = true;
    } catch (e) {
      debugPrint('[RecipeData] could not load recipes: $e');
      _recipes = {};
    }
  }

  RecipeDef? recipe(String id) => _recipes[id];
}
