import 'package:flutter/material.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('catalog, home and formula copy is unchanged in English and Spanish',
      () {
    final en = lookupAppLocalizations(const Locale('en'));
    final es = lookupAppLocalizations(const Locale('es'));

    expect(en.catalogSwitchToMiniatures, 'Switch to miniatures');
    expect(es.catalogSwitchToMiniatures, 'Cambiar a miniaturas');
    expect(en.tabFavorites, 'Favorites');
    expect(es.tabFavorites, 'Favoritos');
    expect(en.catalogRecent, 'Recent');
    expect(es.catalogRecent, 'Recientes');
    expect(en.tabExplore, 'Explore');
    expect(es.tabExplore, 'Explorar');
    expect(en.catalogAllDimensions, 'All dimensions');
    expect(es.catalogAllDimensions, 'Todas las dimensiones');
    expect(en.catalogSearchByNameFormulaOrFamily,
        'Search by name, formula or family');
    expect(es.catalogSearchByNameFormulaOrFamily,
        'Buscar por nombre, fórmula o familia');
    expect(en.catalogNameFormulaOrFamily, 'Name, formula or family');
    expect(es.catalogNameFormulaOrFamily, 'Nombre, fórmula o familia');
    expect(en.randomCategoriesAll, 'All categories');
    expect(es.randomCategoriesAll, 'Todas las categorías');
    expect(
        en.catalogApproximatePreview, 'Approximate preview; reduced quality');
    expect(es.catalogApproximatePreview,
        'Vista previa aproximada; calidad reducida');
    expect(en.viewerRemoveFromFavorites, 'Remove from favorites');
    expect(es.viewerRemoveFromFavorites, 'Quitar de favoritos');
    expect(en.viewerAddToFavorites, 'Add to favorites');
    expect(es.viewerAddToFavorites, 'Añadir a favoritos');
    expect(en.mathStartingConfiguration, 'Starting configuration');
    expect(es.mathStartingConfiguration, 'Configuración inicial');
    expect(en.mathCurrentRule, 'Current rule / formula');
    expect(es.mathCurrentRule, 'Regla / fórmula actual');
  });
}
