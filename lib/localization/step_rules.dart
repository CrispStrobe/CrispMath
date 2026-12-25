// lib/localization/step_rules.dart
//
// The names of the rules in a step-by-step solution. The step engine gives
// them in English.

const _languages = ['de', 'fr', 'es'];

const Map<String, List<String>> kStepRules = {
  'Apply the quadratic formula': [
    'Lösungsformel anwenden',
    'Appliquer la formule du second degré',
    'Aplicar la fórmula cuadrática'
  ],
  'Cannot decompose': [
    'Nicht zerlegbar',
    'Décomposition impossible',
    'No se puede descomponer'
  ],
  'Characteristic equation': [
    'Charakteristische Gleichung',
    'Équation caractéristique',
    'Ecuación característica'
  ],
  'Compute the discriminant': [
    'Diskriminante berechnen',
    'Calculer le discriminant',
    'Calcular el discriminante'
  ],
  'Constant multiple': [
    'Faktorregel',
    'Facteur constant',
    'Factor constante'
  ],
  'Constant rule': [
    'Konstantenregel',
    'Règle de la constante',
    'Regla de la constante'
  ],
  'Degree too low': ['Grad zu klein', 'Degré trop petit', 'Grado insuficiente'],
  'Differentiate': ['Ableiten', 'Dériver', 'Derivar'],
  'Divide by the coefficient': [
    'Durch den Koeffizienten teilen',
    'Diviser par le coefficient',
    'Dividir entre el coeficiente'
  ],
  'Divide leading terms': [
    'Führende Terme dividieren',
    'Diviser les termes dominants',
    'Dividir los términos principales'
  ],
  'Division by zero': [
    'Division durch null',
    'Division par zéro',
    'División entre cero'
  ],
  'Expand': [
    'Ausmultiplizieren',
    'Développer',
    'Desarrollar'
  ],
  'Exponential rule': [
    'Exponentialregel',
    'Règle de l’exponentielle',
    'Regla de la exponencial'
  ],
  'General solution': [
    'Allgemeine Lösung',
    'Solution générale',
    'Solución general'
  ],
  'Homogeneous solution': [
    'Homogene Lösung',
    'Solution homogène',
    'Solución homogénea'
  ],
  'Identify coefficients': [
    'Koeffizienten ablesen',
    'Identifier les coefficients',
    'Identificar los coeficientes'
  ],
  'Identity': ['Identität', 'Identité', 'Identidad'],
  'Integrate each term': [
    'Jeden Term integrieren',
    'Intégrer chaque terme',
    'Integrar cada término'
  ],
  'Integrate the fraction': [
    'Bruch integrieren',
    'Intégrer la fraction',
    'Integrar la fracción'
  ],
  'Integration by parts': [
    'Partielle Integration',
    'Intégration par parties',
    'Integración por partes'
  ],
  'Logarithm rule': [
    'Logarithmusregel',
    'Règle du logarithme',
    'Regla del logaritmo'
  ],
  'Logarithm rule (general)': [
    'Logarithmusregel (allgemein)',
    'Règle du logarithme (générale)',
    'Regla del logaritmo (general)'
  ],
  'Move all terms to one side': [
    'Alles auf eine Seite bringen',
    'Tout regrouper d’un côté',
    'Pasar todo a un lado'
  ],
  'Multiply and subtract': [
    'Multiplizieren und abziehen',
    'Multiplier et soustraire',
    'Multiplicar y restar'
  ],
  'No variable present': [
    'Keine Variable vorhanden',
    'Aucune variable',
    'No hay ninguna variable'
  ],
  'Original equation': [
    'Ausgangsgleichung',
    'Équation de départ',
    'Ecuación inicial'
  ],
  'Partial fraction decomposition': [
    'Partialbruchzerlegung',
    'Décomposition en éléments simples',
    'Descomposición en fracciones simples'
  ],
  'Partial-fraction decomposition': [
    'Partialbruchzerlegung',
    'Décomposition en éléments simples',
    'Descomposición en fracciones simples'
  ],
  'Partial-fraction decomposition (repeated roots)': [
    'Partialbruchzerlegung (mehrfache Nullstellen)',
    'Décomposition en éléments simples (racines multiples)',
    'Descomposición en fracciones simples (raíces múltiples)'
  ],
  'Particular solution': [
    'Partikuläre Lösung',
    'Solution particulière',
    'Solución particular'
  ],
  'Polynomial long division': [
    'Polynomdivision',
    'Division euclidienne de polynômes',
    'División de polinomios'
  ],
  'Power rule': ['Potenzregel', 'Règle de la puissance', 'Regla de la potencia'],
  'Power rule (n=1)': [
    'Potenzregel (n = 1)',
    'Règle de la puissance (n = 1)',
    'Regla de la potencia (n = 1)'
  ],
  'Product rule': ['Produktregel', 'Règle du produit', 'Regla del producto'],
  'Products of sines and cosines as a sum': [
    'Produkte aus Sinus und Kosinus als Summe',
    'Produits de sinus et de cosinus en somme',
    'Productos de senos y cosenos como suma'
  ],
  'Quotient rule': ['Quotientenregel', 'Règle du quotient', 'Regla del cociente'],
  'Roots': ['Nullstellen', 'Racines', 'Raíces'],
  'Set up polynomial long division': [
    'Polynomdivision ansetzen',
    'Poser la division de polynômes',
    'Plantear la división de polinomios'
  ],
  'Special function': [
    'Spezielle Funktion',
    'Fonction spéciale',
    'Función especial'
  ],
  'Starting values': [
    'Anfangswerte',
    'Valeurs initiales',
    'Valores iniciales'
  ],
  'Substitute back': [
    'Rücksubstitution',
    'Revenir à la variable',
    'Deshacer el cambio'
  ],
  'Subtract the constant': [
    'Konstante abziehen',
    'Soustraire la constante',
    'Restar la constante'
  ],
  'Sum/difference rule': [
    'Summenregel',
    'Règle de la somme',
    'Regla de la suma'
  ],
  'Sum/difference rule (linearity)': [
    'Summenregel (Linearität)',
    'Règle de la somme (linéarité)',
    'Regla de la suma (linealidad)'
  ],
  'Symbolic solve': [
    'Symbolisch lösen',
    'Résolution symbolique',
    'Resolución simbólica'
  ],
  'Table of integrals': [
    'Grundintegral',
    'Table des primitives',
    'Tabla de integrales'
  ],
  'Treat as equation = 0': [
    'Als Gleichung = 0 lesen',
    'Lire comme équation = 0',
    'Leer como ecuación = 0'
  ],
  'Unevaluated': ['Nicht ausgewertet', 'Non évaluée', 'Sin evaluar'],
};

/// Rules that name a function or another rule: `Derivative of sin`,
/// `Chain rule (Derivative of exp)`.
const Map<String, List<String>> kStepRulePatterns = {
  'Derivative of *': ['Ableitung von *', 'Dérivée de *', 'Derivada de *'],
  'Antiderivative of *': [
    'Stammfunktion von *',
    'Primitive de *',
    'Primitiva de *'
  ],
  'Chain rule (*)': [
    'Kettenregel (*)',
    'Règle de la chaîne (*)',
    'Regla de la cadena (*)'
  ],
  'Linear u-substitution (*)': [
    'Lineare Substitution (*)',
    'Substitution linéaire (*)',
    'Sustitución lineal (*)'
  ],
  'u-substitution (*)': [
    'Substitution (*)',
    'Changement de variable (*)',
    'Cambio de variable (*)'
  ],
  'Trig substitution: *': [
    'Trigonometrische Substitution: *',
    'Substitution trigonométrique : *',
    'Sustitución trigonométrica: *'
  ],
  'Standard form: *': ['Grundintegral: *', 'Forme usuelle : *', 'Forma usual: *'],
};

/// [rule] in [language]; English where there is no other name.
String stepRuleName(String rule, String language) {
  final index = _languages.indexOf(language);
  if (index < 0) return rule;
  // The engine writes the rule inside brackets with a small letter.
  final named = kStepRules[rule] ??
      kStepRules['${rule.substring(0, 1).toUpperCase()}${rule.substring(1)}'];
  if (named != null) return named[index];
  for (final MapEntry(:key, :value) in kStepRulePatterns.entries) {
    final [before, after] = key.split('*');
    if (rule.length > before.length + after.length &&
        rule.toLowerCase().startsWith(before.toLowerCase()) &&
        rule.endsWith(after)) {
      final inner =
          rule.substring(before.length, rule.length - after.length);
      return value[index].replaceFirst('*', stepRuleName(inner, language));
    }
  }
  return rule;
}
