// lib/localization/locales/es.dart
//
// Spanish strings for [AppLocalizations].

part of '../app_localizations.dart';

class EsLocalizations implements AppLocalizations {
  const EsLocalizations();

  @override
  String get navCalculator => 'Calculadora';
  @override
  String get navNotepad => 'Notas';
  @override
  String get notepadDefaultDocName => 'Sin título';
  @override
  String get notepadAddLine => 'Añadir línea';
  @override
  String get notepadDeleteLine => 'Eliminar línea';
  @override
  String get notepadDocumentMenu => 'Menú del documento';
  @override
  String get notepadThisDocument => 'Este documento';
  @override
  String get notepadNewDocument => 'Nuevo documento';
  @override
  String get notepadOpenWelcomeSample => 'Abrir muestra de bienvenida';
  @override
  String get notepadRecalculateAll => 'Recalcular todo';
  @override
  String get notepadRename => 'Renombrar';
  @override
  String get notepadDuplicate => 'Duplicar';
  @override
  String get notepadCopyAsMarkdown => 'Copiar como Markdown';
  @override
  String get notepadDeleteDocument => 'Eliminar documento';
  @override
  String get notepadUndo => 'Deshacer';
  @override
  String get notepadLineDeleted => 'Línea eliminada';
  @override
  String get menuAboutApp => 'Acerca de CrispMath';
  @override
  String get menuSettingsEllipsis => 'Ajustes…';
  @override
  String get menuFile => 'Archivo';
  @override
  String get menuView => 'Visualización';
  @override
  String get menuTools => 'Herramientas';
  @override
  String get menuHelp => 'Ayuda';
  @override
  String get menuCommandPalette => 'Paleta de comandos…';
  @override
  String get menuWorkspaceBackups => 'Copias del espacio de trabajo…';
  @override
  String get menuSync => 'Sincronizar…';
  @override
  String historyStored(String what) => 'Guardado: $what';
  @override
  String historyDefined(String what) => 'Definido: $what';
  @override
  String notepadDocumentDeleted(String name) => 'Documento «$name» eliminado';
  @override
  String get notepadCopiedAsMarkdown => 'Copiado como Markdown';
  @override
  String get notepadCopyResult => 'Copiar resultado';
  @override
  String get notepadCopyAsLatex => 'Copiar como LaTeX';
  @override
  String get notepadCopiedResult => 'Resultado copiado';
  @override
  String get notepadCopiedAsLatex => 'Copiado como LaTeX';
  @override
  String get notepadEmptyTitle => 'Aún no hay documentos';
  @override
  String get notepadEmptyBody =>
      'Crea un nuevo documento o abre la muestra de bienvenida para empezar.';
  @override
  String notepadFreeVars(String names) => 'Sin valor: $names';
  @override
  String notepadBlockedBy(String alias) => 'Bloqueado por $alias';
  @override
  String notepadCycle(String path) => 'Ciclo: $path';
  @override
  String notepadUnknownImport(String name) =>
      'Import desconocido: «$name» no está en las variables globales';
  @override
  String notepadInvalidImport(String name) =>
      'Nombre de import no válido: «$name»';
  @override
  String get notepadEmptyImportList => 'Lista de imports vacía';
  @override
  String notepadUseDirective(String code) => 'Directiva use: $code';
  @override
  String get notepadManageTitle => 'Gestionar notas';
  @override
  String get notepadManageNotepads => 'Gestionar notas…';
  @override
  String get notepadOpenDocument => 'Abrir';
  @override
  String get notepadOpenFile => 'Abrir archivo de hoja de cálculo';
  @override
  String get notepadSaveFile => 'Guardar archivo de hoja de cálculo';
  @override
  String get notepadFileSaved => 'Hoja de cálculo guardada';
  @override
  String get notepadFileOpenFailed => 'No se pudo abrir la hoja de cálculo';
  @override
  String get notepadFileSaveFailed => 'No se pudo guardar la hoja de cálculo';
  @override
  String get notepadExportAsJson => 'Exportar como JSON';
  @override
  String get notepadImportFromJson => 'Importar desde JSON';
  @override
  String get notepadImport => 'Importar';
  @override
  String get notepadImportJsonHint => 'Pega aquí una carga JSON de la nota…';
  @override
  String get notepadJsonCopied => 'JSON de la nota copiado al portapapeles';
  @override
  String notepadJsonImported(String name) => '«$name» importado';
  @override
  String get notepadJsonImportFailed =>
      'Importación fallida: la carga no es un JSON de nota válido';
  @override
  String graphAlreadyPlotted(String name) => 'Ya está dibujado como $name';
  @override
  String get graphErrorEmpty => 'La función está vacía';
  @override
  String get graphErrorUnbalanced =>
      'Paréntesis o corchetes desequilibrados — la función no se puede graficar';
  @override
  String get graphErrorNoVariable =>
      'No contiene ni x ni y, así que no hay nada que dibujar';
  @override
  String graphErrorNoFunction(String name) => 'Todavía no hay una función $name. $name(x) = x^2 crea una';
  @override
  String graphErrorNoPoint(String names) => 'Todavía no hay un punto $names. A = (1, 2) crea uno';
  @override
  String get graphLength => 'longitud';
  @override
  String get figurePoint => 'punto';
  @override
  String get figureSegment => 'segmento';
  @override
  String get figureLine => 'recta';
  @override
  String get figureTriangle => 'triángulo';
  @override
  String get figureCircle => 'circunferencia';
  @override
  String get graphErrorUnreadable =>
      'No se puede dibujar. Prueba y = 2x + 1, x^2 + y^2 = 9 o (3, 4)';
  @override
  String get graphInputHint => '2x + 1, x^2 + y^2 = 9 o (3, 4)';
  @override
  String get graphErrorTrailingOperator =>
      'La función termina con un operador — añade el lado derecho';
  @override
  String get navGraphing => 'Gráficos';
  @override
  String get navAnalysis => 'Análisis';
  @override
  String get navSettings => 'Ajustes';

  @override
  String get historyHere => 'El historial de cálculos aparecerá aquí.';
  @override
  String get keypadShow => 'Mostrar el teclado';
  @override
  String get keypadHide => 'Ocultar el teclado';
  @override
  String get graphOptions => 'Opciones del gráfico';
  @override
  String get startTry => 'Probar';
  @override
  String get startTour => 'Ver el recorrido';
  @override
  String get inputAsText => 'Escribir como texto';
  @override
  String get inputAsFormula => 'Escribir como fórmula';
  @override
  String get historyAsText => 'Historial como texto';
  @override
  String get historyAsFormulas => 'Historial como fórmulas';
  @override
  String get historyLabel => 'Historial:';
  @override
  String get clearButton => 'C';
  @override
  String get clearHistory => 'Borrar historial';
  @override
  String get clearHistoryConfirm =>
      '¿Eliminar todas las entradas del historial de cálculos?';
  @override
  String get searchHistory => 'Buscar en el historial';
  @override
  String get searchHistoryHint => 'Filtrar historial…';
  @override
  String get historyNoMatches => 'No hay entradas coincidentes.';

  @override
  String get graphSampling => 'Actualizando gráfico';
  @override
  String get graphSamplingFailed => 'No se pudo actualizar el gráfico.';
  @override
  String get graphNoRealValues =>
      'No hay valores reales en este intervalo. Revisa la expresión o prueba otro intervalo.';
  @override
  String graphShow(String name) => 'Mostrar $name';
  @override
  String graphHide(String name) => 'Ocultar $name';
  @override
  String get graphRetry => 'Reintentar';
  @override
  String get functionActions => 'Acciones de la función';
  @override
  String get functionEdit => 'Editar';
  @override
  String get functionRemove => 'Eliminar';
  @override
  String get allSlotsFull =>
      'Todas las posiciones de función están ocupadas. Borra una primero.';
  @override
  String get clearAllFunctions => 'Borrar todas las funciones';
  @override
  String get clearAllFunctionsConfirm =>
      '¿Seguro que quieres borrar todas las funciones representadas?';
  @override
  String get cancel => 'Cancelar';
  @override
  String get clearAll => 'Borrar todo';
  @override
  String get zoomIn => 'Acercar';
  @override
  String get zoomOut => 'Alejar';
  @override
  String get resetView => 'Restablecer vista';
  @override
  String get showKeypad => 'Mostrar teclado';
  @override
  String get hideKeypad => 'Ocultar teclado';
  @override
  String get showAnnotations => 'Mostrar raíces y extremos';
  @override
  String get hideAnnotations => 'Ocultar raíces y extremos';
  @override
  String get analyzeFunctions => 'Analizar funciones';
  @override
  String get selectFunctionToAnalyze => 'Selecciona la función a analizar';
  @override
  String get plotButton => 'Representar';
  @override
  String get moduleCurveSketching => 'Estudio de funciones';
  @override
  String get moduleCurveSketchingSubtitle =>
      'Análisis completo de una función f(x)';
  @override
  String get modulePlanes => 'Planos';
  @override
  String get modulePlanesSubtitle =>
      'En forma cartesiana o paramétrica';
  @override
  String get moduleConics => 'Cónicas';
  @override
  String get moduleConicsSubtitle =>
      'Círculos, elipses, parábolas, hipérbolas';
  @override
  String get moduleTriangle => 'Triángulo';
  @override
  String get moduleTriangleSubtitle => 'Todos los lados y ángulos a partir de tres valores';
  @override
  String get trianglePrompt => 'Introduzca tres valores, al menos uno de ellos un lado. A es el ángulo opuesto a a.';
  @override
  String get triangleImpossible => 'No existe tal triángulo.';
  @override
  String get triangleConflict => 'Estos valores no encajan. Bastan tres.';
  @override
  String get triangleTwo => 'Hay dos triángulos posibles:';
  @override
  String get triangleKind => 'Tipo';
  @override
  String get triangleAcute => 'Acutángulo';
  @override
  String get triangleObtuse => 'Obtusángulo';
  @override
  String get triangleRight => 'Rectángulo';
  @override
  String get triangleIsosceles => 'Isósceles';
  @override
  String get triangleEquilateral => 'Equilátero';
  @override
  String get triangleArea => 'Área';
  @override
  String get trianglePerimeter => 'Perímetro';
  @override
  String get triangleHeights => 'Alturas';
  @override
  String get triangleInradius => 'Radio de la circunferencia inscrita';
  @override
  String get triangleCircumradius => 'Radio de la circunferencia circunscrita';
  @override
  String get trianglePlotLabel => 'Dibujo del triángulo';
  @override
  String get moduleStatistics => 'Estadística';
  @override
  String get moduleStatisticsSubtitle =>
      'Resúmenes, regresión, distribuciones';
  @override
  String get module3DTitle => 'Gráfica 3D';
  @override
  String get module3DSubtitle =>
      'Superficies z = f(x, y)';
  @override
  String get module3DFunctionLabel => 'f(x, y)';
  @override
  String get module3DRangeLabel => 'Rango';
  // -- P9-A2 --
  @override
  String get module3DScene => 'Escena 3D';
  @override
  String get module3DSceneSubtitle =>
      'Planos, rectas, esferas, cuádricas';
  @override
  String get scene3DEditPlane => 'Editar plano';
  @override
  String get scene3DPlane => 'Plano';
  @override
  String get scene3DLine => 'Recta';
  @override
  String get scene3DSphere => 'Esfera';
  @override
  String get scene3DColor => 'Color';
  @override
  String get scene3DAdd => 'Añadir';
  @override
  String get scene3DSave => 'Guardar';
  @override
  String get scene3DDelete => 'Eliminar';
  @override
  String get scene3DHide => 'Ocultar';
  @override
  String get scene3DShow => 'Mostrar';

  // -- P9-A3 --
  @override
  String get scene3DAddObject => 'Añadir objeto';
  @override
  String get scene3DEquation => 'Ecuación';
  @override
  String get scene3DEquationHint => 'Una ecuación en x, y y z, como x + y + 2z = 2, x² + y² + z² = 9 o z = sin(x)·cos(y)';
  @override
  String get scene3DEditSurface => 'Editar superficie';
  @override
  String get scene3DName => 'Nombre';
  @override
  String scene3DNoPoints(String names) =>
      'Nada que dibujar: usa números, funciones y $names';
  @override
  String get scene3DAddLine => 'Añadir recta';
  @override
  String get scene3DEditLine => 'Editar recta';
  @override
  String get scene3DAddSphere => 'Añadir esfera';
  @override
  String get scene3DEditSphere => 'Editar esfera';
  @override
  String get scene3DLinePointDir => 'Punto + dirección';
  @override
  String get scene3DLineTwoPoints => 'Dos puntos';
  @override
  String get scene3DLinePoint => 'Punto';
  @override
  String get scene3DLineDirection => 'Dirección';
  @override
  String get scene3DLineFirstPoint => 'Primer punto';
  @override
  String get scene3DLineSecondPoint => 'Segundo punto';
  @override
  String get scene3DLineZeroDirection =>
      'El vector dirección no puede ser cero (o elige dos puntos distintos)';
  @override
  String get scene3DSphereCenter => 'Centro';
  @override
  String get scene3DSphereRadius => 'Radio';
  @override
  String get scene3DSpherePositiveRadius => 'El radio debe ser mayor que cero';

  // -- P9-A4 --
  @override
  String get scene3DIntersectionsEmpty =>
      'Añade dos o más objetos para ver sus intersecciones';
  @override
  String scene3DIntersectionsTitle(int n) =>
      n == 1 ? '1 intersección' : '$n intersecciones';
  @override
  String get intersectionPoint => 'Punto';
  @override
  String get intersectionTwoPoints => 'Dos puntos';
  @override
  String get intersectionLine => 'Recta';
  @override
  String get intersectionCircle => 'Círculo';
  @override
  String intersectionReason(String key) {
    switch (key) {
      case 'parallelPlanes':
        return 'Planos paralelos (sin intersección)';
      case 'coincidentPlanes':
        return 'Planos coincidentes';
      case 'lineParallelToPlane':
        return 'Recta paralela al plano (sin intersección)';
      case 'lineInPlane':
        return 'La recta está contenida en el plano';
      case 'sphereMissesPlane':
        return 'El plano no toca la esfera';
      case 'degeneratePlane':
        return 'Plano degenerado (vector normal cero)';
      case 'parallelLines':
        return 'Rectas paralelas (sin intersección)';
      case 'coincidentLines':
        return 'Rectas coincidentes';
      case 'skewLines':
        return 'Rectas alabeadas (no se encuentran)';
      case 'lineMissesSphere':
        return 'La recta no toca la esfera';
      case 'degenerateLine':
        return 'Recta degenerada (dirección cero)';
      case 'spheresApart':
        return 'Las esferas están demasiado separadas';
      case 'sphereInsideSphere':
        return 'Una esfera está contenida en la otra';
      case 'coincidentSpheres':
        return 'Esferas idénticas';
      case 'numericalFailure':
        return 'Caso numérico límite (prueba con otros valores)';
      // P9-A5b: plano × cuádrica → cónica.
      case 'circle':
        return 'Círculo';
      case 'ellipse':
        return 'Elipse';
      case 'parabola':
        return 'Parábola';
      case 'hyperbola':
        return 'Hipérbola';
      case 'degenerateConic':
        return 'Cónica degenerada (par de rectas o un punto)';
      case 'noConic':
        return 'El plano no toca la cuádrica';
      case 'planeOnQuadric':
        return 'El plano descansa sobre la cuádrica';
      default:
        return key;
    }
  }

  // -- P9-A5 --
  @override
  String get scene3DAddQuadric => 'Añadir cuádrica';
  @override
  String get scene3DEditQuadric => 'Editar cuádrica';
  @override
  String get scene3DQuadricKind => 'Tipo';
  @override
  String get scene3DQuadricSemiAxes => 'Semiejes';
  @override
  String get scene3DQuadricPositiveSemiAxes =>
      'Los semiejes deben ser positivos (a, b, c > 0)';
  @override
  String get quadricKindEllipsoid => 'Elipsoide';
  @override
  String get quadricKindCone => 'Cono elíptico';
  @override
  String get quadricKindCylinder => 'Cilindro elíptico';
  @override
  String get quadricKindParaboloid => 'Paraboloide elíptico';
  @override
  String get quadricKindHyperboloid1 => 'Hiperboloide (1 hoja)';
  @override
  String get quadricKindHyperboloid2 => 'Hiperboloide (2 hojas)';

  // -- P9-A5c.3 --
  @override
  String get conicOpenIn3DScene => 'Abrir en escena 3D';
  // -- P9-A6 --
  @override
  String get scene3DAddParametricSurface => 'Añadir superficie paramétrica';
  @override
  String get scene3DEditParametricSurface => 'Editar superficie paramétrica';
  @override
  String get scene3DAddParametricCurve => 'Añadir curva paramétrica';
  @override
  String get scene3DEditParametricCurve => 'Editar curva paramétrica';
  @override
  String get scene3DParametricSurface => 'Superficie paramétrica';
  @override
  String get scene3DParametricCurve => 'Curva paramétrica';

  @override
  String get moduleUnitConverterTitle => 'Conversor de unidades';
  @override
  String get moduleUnitConverterSubtitle =>
      'Moneda, longitud, energía y más';
  @override
  String get sectionVariables => 'Variables';
  @override
  String get sectionGraphFunctions => 'Funciones gráficas';
  @override
  String get funcCtxShowOnGraph => 'Mostrar en la gráfica';
  @override
  String get funcCtxAnalyze => 'Analizar (estudio de la función)';
  @override
  String get funcCtxDifferentiate => 'Derivar';
  @override
  String get funcCtxIntegrate => 'Integrar';
  @override
  String get funcCtxSolve => 'Resolver f(x) = 0';
  @override
  String get funcCtxCopy => 'Copiar expresión';
  @override
  String get settingsGroupAppearance => 'Apariencia';

  @override
  String get settingsGroupData => 'Datos';

  @override
  String get settingsGroupRecognition => 'Escaneo y asistente';


  @override
  String get funcEditorAnalyzeTooltip => 'Analizar esta función';
  @override
  String get unitDimLength => 'Longitud';
  @override
  String get unitDimTime => 'Tiempo';
  @override
  String get unitDimMass => 'Masa';
  @override
  String get unitDimTemperature => 'Temperatura';
  @override
  String get unitDimVelocity => 'Velocidad';
  @override
  String get unitDimAngle => 'Ángulo';
  @override
  String get planeAnalysisTitle => 'Análisis de plano';
  @override
  String get planeRepCoordinate => 'Coordenadas';
  @override
  String get planeRepParametric => 'Paramétrica';
  @override
  String get curveResultDerivatives => 'Derivadas';
  @override
  String get curveResultYIntercept => 'Intersección con Y';
  @override
  String get curveResultRoots => 'Raíces';
  @override
  String get curveResultExtrema => 'Extremos (Mínimos/Máximos)';
  @override
  String get curveResultInflectionPoints => 'Puntos de inflexión';
  @override
  String get extremumSaddlePoint => 'Punto de silla';
  @override
  String get curveNone => 'Ningún punto';
  @override
  String curveSearched(String from, String to) =>
      'Buscado de x = $from a $to; puede haber más fuera.';
  @override
  String get curveEnterFunctionOfX =>
      'Introduzca una función de x, por ejemplo x^3 - 3x.';
  @override
  String get extremumLocalMinimum => 'Mínimo local';
  @override
  String get extremumLocalMaximum => 'Máximo local';
  @override
  String get extremumCriticalPoint => 'Punto crítico';
  @override
  String get statisticsTitle => 'Estadística';
  @override
  String get statsTabDescriptive => 'Descriptiva';
  @override
  String get statsTabRegression => 'Regresión';
  @override
  String get statsTabDistributions => 'Distribuciones';
  @override
  String get statsTabTests => 'Pruebas';
  @override
  String get statsDescCount => 'Conteo';
  @override
  String get statsDescSum => 'Suma';
  @override
  String get statsDescMean => 'Media';
  @override
  String get statsDescMedian => 'Mediana';
  @override
  String get statsDescMode => 'Moda';
  @override
  String get statsDescMin => 'Mín';
  @override
  String get statsDescMax => 'Máx';
  @override
  String get statsDescRange => 'Rango';
  @override
  String get statsDescVariance => 'Varianza';
  @override
  String get statsDescStddev => 'Desviación típica';
  @override
  String get statsDescQ1 => 'Q1';
  @override
  String get statsDescQ3 => 'Q3';
  @override
  String get statsDescIqr => 'RIQ';
  @override
  String get helpGroupProbability => 'Probabilidad';
  @override
  String get helpFnRrefDescription =>
      'Forma escalonada reducida (Gauss-Jordan)';

  @override
  String get settingsTitle => 'Ajustes';
  @override
  String get settingsNumberFormat => 'Formato numérico';
  @override
  String settingsNumberFormatDecimalPlaces(int n) => 'Decimales: $n';
  @override
  String get settingsAutoBindSolve =>
      'Guardar las soluciones como variables';
  @override
  String get settingsAutoBindSolveSubtitle =>
      'Después de solve(ec, x), x es la solución.';
  @override
  String get settingsNumberFormatInteger => 'Entero (129)';
  @override
  String get settingsNumberFormatOneDecimal => 'Un decimal (129,0)';
  @override
  String get settingsNumberFormatTwoDecimal => 'Dos decimales (129,00)';
  @override
  String get settingsLanguage => 'Idioma';
  @override
  String get settingsLanguageEnglish => 'English';
  @override
  String get settingsLanguageGerman => 'Deutsch';
  @override
  String get settingsLanguageFrench => 'Français';
  @override
  String get settingsLanguageSpanish => 'Español';
  @override
  String get settingsTheme => 'Tema';
  @override
  String get settingsThemeSystem => 'Según el sistema';
  @override
  String get settingsThemeLight => 'Claro';
  @override
  String get settingsThemeDark => 'Oscuro';
  @override
  String get aboutTitle => 'Acerca de CrispMath';
  @override
  String get aboutTagline => 'Calculadora CAS simbólica basada en SymEngine';
  @override
  String aboutVersion(String version) => 'Versión $version';
  @override
  String get aboutServiceProvider => 'Proveedor';
  @override
  String get aboutContact => 'Contacto';
  @override
  String get aboutPrivacy => 'Privacidad';
  @override
  String get aboutPrivacyText =>
      'CrispMath funciona íntegramente en el dispositivo. Ningún cálculo, '
      'entrada del historial o variable de usuario se envía a un servidor. '
      'La aplicación no recopila datos de telemetría ni contacta servicios '
      'remotos.';
  @override
  String get aboutDisclaimer => 'Aviso legal';
  @override
  String get aboutDisclaimerText =>
      'CrispMath se ofrece «tal cual», sin garantía alguna. El motor '
      'simbólico puede devolver resultados imprecisos para entradas '
      'numéricas mal condicionadas o expresiones simbólicas no '
      'soportadas. Verifica de forma independiente los cálculos críticos.';
  @override
  String get aboutLicense => 'Licencia';
  @override
  String get aboutLicenseText =>
      'CrispMath es software libre publicado bajo la GNU Affero General '
      'Public License versión 3 o posterior, con un permiso para tiendas '
      'de apps. Las bibliotecas GMP/MPFR/MPC/FLINT incluidas conservan sus '
      'propias licencias LGPL; los detalles de código fuente, build y '
      'relink están en Licencias de código abierto.';
  @override
  String get aboutOpenSourceLicenses => 'Licencias de código abierto';
  @override
  String get settingsAbout => 'Acerca de CrispMath';
  @override
  String get matrixDiagnosticsTitle => 'Autoprueba de matrices';
  @override
  String get matrixDiagnosticsSubtitle =>
      'Comprobar det / inv / transpose / + / * vía el puente nativo.';
  @override
  String matrixDiagnosticsSummary(int passed, int total) =>
      '$passed de $total comprobaciones superadas';
  @override
  String get unitConverterTitle => 'Conversor de unidades';
  @override
  String get unitConverterSubtitle =>
      'Longitud / tiempo / masa / temperatura / velocidad / ángulo.';

  @override
  String get selectFunction => 'Insertar una función';

  @override
  String get dialogInsert => 'Insertar';
  @override
  String get dialogClose => 'Cerrar';
  @override
  String get dialogShowSteps => 'Ver pasos';
  @override
  String get dialogVariable => 'Variable';
  @override
  String get dialogExpression => 'Expresión';
  @override
  String get dialogValue => 'Valor';
  @override
  String get dialogFunction => 'Función f(x)';

  @override
  String get integralTitle => 'Integral';
  @override
  String get nthRootTitle => 'Raíz n-ésima';
  @override
  String get nthRootBase => 'Valor bajo la raíz';
  @override
  String get limitTitle => 'Límite';
  @override
  String get limitApproaches => 'tiende a';
  @override
  String get substituteTitle => 'Sustituir';

  @override
  String get differentiationStepsTitle => 'Pasos de derivación';
  @override
  String differentiationStepsHeader(String variable) =>
      'Derivando respecto a $variable:';
  @override
  String get solveStepsTitle => 'Pasos de resolución';
  @override
  String get odeStepsTitle => 'Pasos de resolución de la EDO';
  @override
  String get solveStepsEquationLabel => 'Ecuación o expresión';
  @override
  String get solveStepsSolveFor => 'Resolver para';
  @override
  String get solveStepsHint => 'p. ej. 2x + 3 = 7  o  x^2 - 5x + 6';
  @override
  String solveStepsHeader(String variable) => 'Resolviendo para $variable:';
  @override
  String get integrationStepsTitle => 'Pasos de integración';
  @override
  String get integrationStepsIntegrandLabel => 'Integrando';
  @override
  String get integrationStepsWrt => 'Integrar respecto a';
  @override
  String get integrationStepsHint => 'p. ej. x^2  o  sin(x) + 2x';
  @override
  String integrationStepsHeader(String variable) =>
      'Integrando respecto a $variable:';

  @override
  String get errorSolveFormat =>
      'Error: el formato de solve() es solve(ecuación, variable)';
  @override
  String get errorInvalidSolve => 'Error: sintaxis de solve() inválida';
  @override
  String get errorInvalidDiff => 'Error: sintaxis de d/dx() inválida';
  @override
  String get errorInvalidFactor => 'Error: sintaxis de factor() inválida';
  @override
  String get errorInvalidExpand => 'Error: sintaxis de expand() inválida';
  @override
  String get errorInvalidSimplify => 'Error: sintaxis de simplify() inválida';
  @override
  String get errorGcdArgs => 'Error: gcd() requiere exactamente 2 argumentos';
  @override
  String get errorInvalidGcd => 'Error: sintaxis de gcd() inválida';
  @override
  String get errorLcmArgs => 'Error: lcm() requiere exactamente 2 argumentos';
  @override
  String get errorInvalidLcm => 'Error: sintaxis de lcm() inválida';

  @override
  String get errorMissingAns => 'No hay Ans en la memoria.';
  @override
  String get errorParse =>
      'No se pudo analizar la expresión. Revisa paréntesis sin pareja, erratas u operadores ausentes.';
  @override
  String get errorUnbalancedParen =>
      'Hay un paréntesis de cierre sin su correspondiente apertura.';
  @override
  String get errorDivisionByZero => 'División por cero.';
  @override
  String errorUnknownFunction(String name) =>
      '\u0022$name\u0022 no es una función conocida. Revisa la ortografía.';
  @override
  String errorUnitsDiffer(String a, String b) =>
      '$a y $b no miden lo mismo.';
  @override
  String errorCannotConvert(String from, String to) =>
      'No se puede convertir $from a $to.';
  @override
  String errorUsage(String signature) => 'Uso: $signature';
  @override
  String errorNeedsPlainNumber(String unit) =>
      'Aquí se necesita un número sin unidad, no $unit.';
  @override
  String get errorOutsideDomain => 'No hay resultado para este argumento.';
  @override
  String get errorIntegralDiverges => 'Esta integral no tiene un valor finito: no converge.';
  @override
  String get errorIntegralUndecided => 'No se pudo decidir si esta integral tiene un valor finito.';
  @override
  String get errorPartialFractions => 'La descomposición necesita una fracción de polinomios, por ejemplo 1/(x^2 - 1).';
  @override
  String errorStartingValue(String text) => 'No es un valor inicial: $text. Escríbelo así: y(0) = 1.';
  @override
  String errorStartingValuesMisfit(String solution) => 'Estos valores iniciales no encajan con la solución $solution.';
  @override
  String get errorCannotSolveOde => 'No se encontró ninguna solución para esta ecuación diferencial.';
  @override
  String get errorNoRealSolution => 'No se encontró ninguna solución real.';
  @override
  String get errorNoAntiderivative =>
      'No se encontró ninguna primitiva. Con límites se puede calcular el valor, por ejemplo integrate(f, x, 0, 1).';
  @override
  String get errorCannotSolveInequality => 'No se pudo resolver esta inecuación.';
  @override
  String get errorCannotSolve => 'No se pudo resolver esta ecuación.';
  @override
  String get errorCannotDifferentiate => 'No se encontró la derivada de esta expresión.';
  @override
  String errorComplexEigenvectors(String values) =>
      'Los vectores propios son complejos. Valores propios: $values';
  @override
  String logNotice(String works) =>
      'log es ahora en base 10, como en otras calculadoras; ln es el logaritmo natural. Estos elementos guardados usan log y pueden dar otros resultados: $works';
  @override
  String get errorSumDiverges => 'Esta suma no tiene un valor finito.';
  @override
  String get errorNoSumFormula => 'No se conoce ninguna fórmula para esto. Use números como límites.';
  @override
  String get errorUndetermined => 'No se pudo determinar para esta función.';
  @override
  String get errorNoSuchPoint => 'Esta función no tiene ningún punto así.';
  @override
  String get errorNoAsymptotes => 'Esta función no tiene asíntotas.';
  @override
  String get errorEndless => 'Hay infinitas soluciones. Indique ambos límites, por ejemplo entre 0 y 2pi.';
  @override
  String get errorNotPeriodic => 'Esta función no es periódica.';
  @override
  String get curveResultShape => 'Resumen';
  @override
  String get curveDomain => 'Dominio';
  @override
  String get curveRange => 'Recorrido';
  @override
  String get curveSymmetry => 'Simetría';
  @override
  String get curveEven => 'Par: simétrica respecto al eje y';
  @override
  String get curveOdd => 'Impar: simétrica respecto al origen';
  @override
  String get curvePeriod => 'Período';
  @override
  String get curveAsymptotes => 'Asíntotas';
  @override
  String get errorInfiniteSum => 'No se pudo calcular esta suma infinita.';
  @override
  String errorUnknownWords(String words) => 'Estas palabras no significan nada aquí: $words';
  @override
  String errorNumbersSideBySide(String a, String b) => 'Falta un operador entre $a y $b.';
  @override
  String errorSignsSideBySide(String a, String b) => 'Falta un número entre $a y $b.';
  @override
  String errorNothingAfter(String sign) => 'Falta algo después de $sign.';
  @override
  String truth(bool value) => value ? 'verdadero' : 'falso';
  @override
  String didYouMean(String input) => '¿Quisiste decir $input?';
  @override
  String currencyRateNote(String month) => 'Cambio aproximado de $month';
  @override
  String get ratesUpdate => 'Actualizar los tipos';
  @override
  String get ratesTitle => 'Tipos de cambio';
  @override
  String ratesBuiltIn(String month) => '$month, incluidos. Al actualizar se piden a frankfurter.dev los tipos del Banco Central Europeo.';
  @override
  String ratesOfDay(String day) => 'Banco Central Europeo, $day';
  @override
  String ratesUpdated(String day) => 'Los cálculos nuevos usan los tipos del $day.';
  @override
  String get ratesFailed => 'No se pudieron actualizar los tipos. Se siguen usando los anteriores.';
  @override
  String get errorManySolutions => 'Estas ecuaciones tienen infinitas soluciones.';
  @override
  String get errorCannotSolveSystem => 'No se pudieron resolver estas ecuaciones.';
  @override
  String get resultNoSolution => 'Sin solución';
  @override
  String get resultNoRealSolution => 'Sin solución real';
  @override
  String errorUnknownTarget(String name) =>
      'Unidad o formato desconocido: $name';
  @override
  String errorNumberAmbiguous(String number, String first, String second) =>
      '$number se puede leer de dos maneras. Escribe $first o $second.';
  @override
  String errorNotANumber(String number) =>
      '$number no es un número. Revisa los puntos y las comas.';
  @override
  String get errorPlainNumber => 'un número sin unidad';
  @override
  String errorWrongArity(String name) =>
      '\u0022$name\u0022 recibió un número de argumentos incorrecto.';
  @override
  String get errorNativeRequired =>
      'Esta operación necesita la biblioteca matemática nativa, no cargada en esta plataforma.';
  @override
  String get errorNativeRequiredWeb =>
      'El cálculo simbólico (solve, factor, integrate, …) necesita la app de escritorio o móvil — no disponible en el navegador.';
  @override
  String get webBannerCasLoading =>
      'Cargando el motor simbólico en el navegador… solve, factor e integrate estarán disponibles en cuanto termine.';
  @override
  String get webBannerCasPartial =>
      'El CAS simbólico completo —incluidas las funciones de alta precisión y teoría de números (isprime, factorint, evalf, Bessel)— funciona aquí, en tu navegador. Solo la factorización multivariada sigue necesitando la app de escritorio o móvil.';
  @override
  String get webBannerCasUnavailable =>
      'Versión navegador: el CAS simbólico, la alta precisión y la teoría de números necesitan la app de escritorio o móvil. La estadística, matrices, Sudoku/CSP, unidades y la calculadora funcionan aquí.';
  @override
  String get webDownloadApp => 'Obtener la app';
  @override
  String get errorIntegrateNotImplemented =>
      'La integración simbólica no está disponible en esta versión. Usa ∫ con límites para un resultado numérico (definido).';
  @override
  String get errorMatrixLiteral =>
      'El literal de matriz no es válido. Usa el formato [a,b; c,d] o el editor de matrices.';
  @override
  String get errorInternalMatrixDisposed =>
      'La referencia interna a la matriz ya no es válida. Vuelve a ejecutar la operación.';
  @override
  String errorInvalidSyntax(String op) =>
      'Los argumentos pasados a $op() no tenían el formato esperado. Consulta el ejemplo en la ayuda / Acerca de.';

  @override
  String get exportDataTitle => 'Exportar datos';
  @override
  String get exportDataSubtitle =>
      'El JSON de abajo contiene todo lo que CrispMath ha guardado en este dispositivo: historial, variables, funciones, parámetros, ajustes. Cópialo a una nota o documento en la nube antes de reinstalar.';
  @override
  String get exportDataCopy => 'Copiar al portapapeles';
  @override
  String get exportDataCopied => 'Copiado al portapapeles';
  @override
  String get historyEntryCopyResult => 'Copiar resultado';
  @override
  String get historyEntryCopyLatex => 'Copiar como LaTeX';
  @override
  String get historyEntryCopyLatexSubtitle =>
      'Pegar en Word/Notion/Markdown para matemáticas con formato';
  @override
  String get historyEntryReuse => 'Reutilizar expresión';
  @override
  String get historyEntryCopied => 'Copiado';
  @override
  String get historyEntryInsertResult => 'Insertar resultado';
  @override
  String get historyEntryInsertExpression => 'Insertar expresión';
  @override
  String get historyEntryDelete => 'Eliminar';
  @override
  String get historyEntryDeleted => 'Cálculo eliminado';
  @override
  String get undo => 'Deshacer';
  @override
  String get numberFormatAutomatic => 'Automático';
  @override
  String get numberFormatFixed => 'Decimales fijos';
  @override
  String get numberFormatScientific => 'Científico';
  @override
  String get numberFormatEngineering => 'Ingeniería';
  @override
  String settingsSignificantDigits(int n) => 'Cifras significativas: $n';
  @override
  String get settingsDigitGrouping => 'Grupos de cifras';
  @override
  String get settingsDecimalComma => 'Coma decimal';
  @override
  String get settingsSecondResult => 'Mostrar también los resultados como';
  @override
  String get settingsSecondResultNone => 'No';

  // -- Round 91 --
  @override
  String get integralFrom => 'desde';
  @override
  String get integralTo => 'hasta';
  @override
  String get storeNameForm => 'Letras, cifras y _, empezando por una letra';
  @override
  String get storeAsFunctionLabel => 'Función';
  @override
  String get varViewerHint => 'Escribe a = 5 para guardar un valor.';
  @override
  String storeReplaces(String old) => 'Sustituye $old';
  @override
  String get storeAsVariable => 'Guardar como variable';
  @override
  String get storeAsFunction => 'Guardar como función';
  @override
  String get storeVariableTitle => 'Guardar como variable';
  @override
  String get storeFunctionTitle => 'Guardar como función';
  @override
  String get storeNameLabel => 'Nombre';
  @override
  String get storeButton => 'Guardar';
  @override
  String storeSavedAs(String name) => 'Guardado como $name';

  // -- R91b --

  @override
  String get settingsExportData => 'Exportar datos';
  @override
  String get settingsHelp => 'Ayuda y referencia de funciones';
  @override
  String get settingsHighContrast => 'Alto contraste';
  @override
  String get settingsTextScale => 'Tamaño del texto';

  @override
  String get settingsExactIntegerMode =>
      'Todas las cifras de los enteros grandes';
  @override
  String get settingsExactIntegerModeSubtitle =>
      '100! con sus 158 cifras. Desactivado: redondeado, 9,33e157.';
  @override
  String get settingsAngleMode => 'Unidad de ángulo';
  @override
  String get angleRadians => 'Radianes';
  @override
  String get angleDegrees => 'Grados sexagesimales';
  @override
  String get angleGradians => 'Gradianes';
  @override
  String exactIntegerBadge(int digits) => 'Entero exacto · $digits dígitos';
  @override
  String get exactIntegerTapToCopy => 'Toca para copiar';

  @override
  String get calculating => 'Calculando…';

  @override
  String get moduleSudokuTitle => 'Solucionador de Sudoku';
  @override
  String get moduleSudokuSubtitle =>
      'Resuelto paso a paso';
  @override
  String get sudokuSolveButton => 'Resolver';
  @override
  String get sudokuClearCell => 'Borrar';
  @override
  String get sudokuClearToStart => 'Reiniciar';
  @override
  String get sudokuSolvedCorrectly => '¡Resuelto!';
  @override
  String get sudokuFilledWithErrors => 'Con errores';
  @override
  String get sudokuWinOverlayTapHint => 'Toca para cerrar';
  @override
  String get sudokuPresetLabelChooser => 'Cuadrícula';
  @override
  String get sudokuPresetCustom => 'Personalizada';
  @override
  String sudokuPresetLabel(String id) {
    switch (id) {
      case 'small4x4Easy':
        return '4×4 fácil';
      case 'small4x4Medium':
        return '4×4 medio';
      case 'small4x4Hard':
        return '4×4 difícil';
      case 'medium6x6':
        return '6×6 medio';
      case 'eight8x8':
        return '8×8 medio';
      case 'eight8x8X':
        return '8×8 Sudoku-X medio';
      case 'eight8x8Disjoint':
        return '8×8 Disjunto medio';
      case 'eight8x8Killer':
        return '8×8 Killer';
      case 'ten10x10':
        return '10×10 medio';
      case 'twelve12x12':
        return '12×12 medio';
      case 'fifteen15x15':
        return '15×15 medio';
      case 'standard9x9Easy':
        return '9×9 fácil';
      case 'standard9x9Medium':
        return '9×9 medio';
      case 'standard9x9Hard':
        return '9×9 difícil (AI Escargot)';
      case 'standard9x9XEasy':
        return '9×9 Sudoku-X fácil';
      case 'killer4x4':
        return '4×4 Killer';
      case 'killer9x9':
        return '9×9 Killer';
    }
    return id;
  }

  @override
  String get sudokuVisualizerHeader => 'Visualizador de búsqueda';
  @override
  String get sudokuPlay => 'Reproducir';
  @override
  String get sudokuPause => 'Pausa';
  @override
  String get sudokuRestart => 'Reiniciar';
  @override
  String get sudokuSpeedSlow => 'Lento';
  @override
  String get sudokuSpeedMed => 'Medio';
  @override
  String get sudokuSpeedFast => 'Rápido';
  @override
  String get sudokuGenerateButton => 'Generar';
  @override
  String get sudokuGenerateSection => 'Puzzle nuevo';
  @override
  String get sudokuDifficultyEasy => 'Fácil';
  @override
  String get sudokuDifficultyMedium => 'Medio';
  @override
  String get sudokuDifficultyHard => 'Difícil';
  @override
  String get sudokuVariantRegular => 'Clásico';
  @override
  String get sudokuVariantX => 'Sudoku-X';
  @override
  String get sudokuVariantKiller => 'Killer';
  @override
  String get sudokuVariantDisjoint => 'Disjunto';
  @override
  String get sudokuCheckUnique => 'Comprobar unicidad';
  @override
  String get sudokuUniqueSolution => 'Solución única';
  @override
  String get sudokuMultipleSolutions => 'Varias soluciones';
  @override
  String get sudokuShowHints => 'Mostrar pistas';
  @override
  String get sudokuShowHintsSubtitle =>
      'Notas a lápiz: para cada casilla vacía, los dígitos aún no '
      'eliminados por fila, columna, bloque o diagonal.';
  @override
  String get sudokuHintLevelOff => 'Desactivado';
  @override
  String get sudokuHintLevelBasic => 'Básico';
  @override
  String get sudokuHintLevelAdvanced => 'Avanzado';
  @override
  String get sudokuHintLevelAdvancedHelp =>
      'El modo avanzado ejecuta el solver CSP completo en cada '
      'candidato, detectando también los singles ocultos y los pares '
      'desnudos. Más lento — tarda unos segundos en sudokus 9×9 '
      'difíciles.';
  @override
  String get sudokuHintLevelComputing => 'Calculando pistas avanzadas…';

  @override
  String sudokuConstraintRow(int row) => 'Fila $row';
  @override
  String sudokuConstraintCol(int col) => 'Columna $col';
  @override
  String sudokuConstraintBox(int box) => 'Bloque $box';
  @override
  String sudokuConstraintCage(int cage, int sum) => 'Jaula $cage (suma $sum)';
  @override
  String get sudokuConstraintMainDiagonal => 'Diagonal principal';
  @override
  String get sudokuConstraintAntiDiagonal => 'Antidiagonal';
  @override
  String sudokuConstraintDisjointGroup(int group) => 'Grupo disjunto $group';
  @override
  String sudokuStepStart(int clues) =>
      'Inicio: $clues pistas. Las anotaciones muestran los dígitos que '
      'cada celda vacía aún admite: un dígito se descarta cuando una '
      'celda de la misma fila, columna o caja ya lo contiene.';
  @override
  String sudokuStepNakedSingle(String cell, int value, int eliminated) =>
      'Único desnudo: $cell solo tiene un candidato, así que es $value. '
      'Eso elimina $value de $eliminated celdas vecinas.';
  @override
  String sudokuStepHiddenSingle(String unit, int value, String cell) =>
      'Único oculto: en $unit, $value solo cabe en $cell, aunque $cell '
      'tenga otros candidatos.';
  @override
  String sudokuStepGuess(String cell, int value, String alternatives) =>
      'No queda ningún paso lógico, así que el solucionador supone. '
      'Elige $cell '
      'porque tiene menos candidatos, prueba $value y guarda '
      '$alternatives para retroceder.';
  @override
  String sudokuStepLastOption(String cell, int value) =>
      'Última opción: las demás opciones para $cell fallaron, así que es '
      '$value (según las suposiciones anteriores).';
  @override
  String sudokuStepContradictionCell(String cell) =>
      'Contradicción: $cell no tiene candidatos.';
  @override
  String sudokuStepContradictionUnit(String unit, int value) =>
      'Contradicción: $value no tiene sitio en $unit.';
  @override
  String sudokuStepBacktrack(String cell) =>
      'Retroceso: deshacer todo desde la suposición en $cell y probar su '
      'siguiente opción.';
  @override
  String get sudokuStepSolved =>
      'Resuelto: todas las celdas están llenas y se cumplen todas las '
      'reglas.';
  @override
  String sudokuExplainStats(
          int naked, int hidden, int guesses, int backtracks, int depth) =>
      [
        if (naked > 0) 'Únicos desnudos $naked',
        if (hidden > 0) 'Únicos ocultos $hidden',
        if (guesses > 0) 'Suposiciones $guesses',
        if (backtracks > 0) 'Retrocesos $backtracks',
        if (depth > 0) 'Profundidad máx. $depth',
      ].join(' · ');
  @override
  String get sudokuExplainLogicOnly =>
      'Resuelto solo con lógica: no hizo falta suponer.';
  @override
  String sudokuExplainTruncated(int shown) =>
      'Se muestran los primeros $shown pasos; la resolución continuó.';
  @override
  String sudokuStepCage(int sum, int size, String combos, int removed) =>
      'Suma de jaula: $size celdas deben sumar $sum con dígitos distintos. '
      'Los conjuntos posibles de dígitos son $combos. Sus asignaciones a las '
      'celdas que cumplen las restricciones muestran que $removed candidatos '
      'no pueden usarse en sus respectivas celdas y se eliminan.';
  @override
  String sudokuStepLocked(int digit, String unit, String other, int removed) =>
      'Candidatos bloqueados: en $unit, $digit solo cabe en celdas que '
      'también pertenecen a $other. Caiga donde caiga, $other tendrá allí '
      'su $digit, así que $digit se elimina de otras $removed celdas de '
      '$other.';
  @override
  String sudokuStepNakedSubset(
          int size, String cells, String digits, String unit, int removed) =>
      '${size == 2 ? 'Par' : 'Trío'} desnudo: $cells en $unit solo '
      'contienen $digits, así que esos dígitos van en estas $size celdas y '
      'se eliminan del resto de $unit ($removed candidatos).';
  @override
  String sudokuStepHiddenSubset(
          int size, String digits, String unit, String cells, int removed) =>
      '${size == 2 ? 'Par' : 'Trío'} oculto: en $unit, $digits solo caben '
      'en $cells, así que esas celdas los toman y pierden sus otros '
      'candidatos ($removed eliminados).';
  @override
  String sudokuStepContradictionCage(int sum) =>
      'Contradicción: la jaula de $sum ya no puede alcanzar su suma.';
  @override
  String sudokuExplainEliminations(
          int cages, int locked, int nakedSubsets, int hiddenSubsets) =>
      [
        if (cages > 0) 'Sumas de jaula $cages',
        if (locked > 0) 'Candidatos bloqueados $locked',
        if (nakedSubsets > 0) 'Pares/tríos desnudos $nakedSubsets',
        if (hiddenSubsets > 0) 'Pares/tríos ocultos $hiddenSubsets',
      ].join(' · ');
  @override
  String get sudokuSearchTreeTitle => 'Árbol de búsqueda';
  @override
  String get sudokuSearchTreeHint =>
      'Cada punto es una suposición y sus hijos son suposiciones '
      'posteriores. Los puntos rojos llevaron a una contradicción, los '
      'verdes son el camino a la solución. El punto con anillo es la '
      'suposición vigente en el paso actual.';
  @override
  String sudokuSearchTreeTruncated(int shown) =>
      'Se muestran las primeras $shown suposiciones.';
  @override
  String get sudokuStepPrevious => 'Paso anterior';
  @override
  String get sudokuStepNext => 'Paso siguiente';
  @override
  String get sudokuEnterClues =>
      'Introducir pistas: toca una celda y luego un dígito para analizar '
      'tu propio sudoku.';
  @override
  String get sudokuConstraintStartingPosition => 'Posición inicial';
  @override
  String sudokuError(SudokuError error) => switch (error.kind) {
        SudokuErrorKind.unsupported => 'Sudoku no compatible.',
        SudokuErrorKind.clashingClues =>
          'Las pistas ya infringen una regla.',
        SudokuErrorKind.noSolution => 'Este Sudoku no tiene solución.',
        SudokuErrorKind.placementLimit =>
          'Búsqueda detenida tras ${error.limit} colocaciones.',
        SudokuErrorKind.cageWorkLimit =>
          'Búsqueda detenida al alcanzar el límite de trabajo de las '
              'jaulas (${error.limit}).',
      };

  @override
  String get moduleConstraintsTitle => 'Problemas de restricciones';
  @override
  String get moduleConstraintsSubtitle =>
      'Ecuaciones enteras y criptoaritmos';
  @override
  String get constraintsTabDiophantine => 'Diofántico';
  @override
  String get constraintsTabCryptarithm => 'Criptoaritmo';
  @override
  String get constraintsTabDsl => 'Texto libre';
  @override
  String get constraintsTabFlatZinc => 'FlatZinc';
  @override
  String get constraintsTabMagicSquare => 'Cuadrado mágico';
  @override
  String get constraintsMagicIntro =>
      'Genera un cuadrado mágico del orden elegido: los números 1..N² '
      'dispuestos de modo que cada fila, cada columna y ambas diagonales '
      'tengan la misma suma. Cada «Generar» muestra una orientación '
      'distinta de una solución.';
  @override
  String get constraintsMagicSize => 'Tamaño';
  @override
  String constraintsMagicConstant(int m) => 'Constante mágica: $m';
  @override
  String constraintsSoftScore(int satisfied, int total) =>
      'Satisfacción: $satisfied / $total';
  @override
  String get constraintsMagicGenerate => 'Generar';
  @override
  String get constraintsMagicHint =>
      'Cada fila, columna y diagonal suma la constante mágica.';
  @override
  String get constraintsDslIntro =>
      'Declare variables con `vars: x, y in 1..9`, '
      'use `allDifferent(x, y, z)` para distinción, '
      'y escriba cualquier otra línea como restricción '
      '(p. ej. `x + 2*y == 10`).';
  @override
  String get constraintsDslInputLabel => 'Programa de restricciones';
  @override
  String get constraintsDslExamplesButton => 'Ejemplos';
  @override
  String get constraintsDslExamplesTooltip => 'Cargar un ejemplo prediseñado';
  @override
  String constraintsDslExampleTitle(String id) {
    switch (id) {
      case 'magicSum':
        return 'Suma mágica de 3 dígitos';
      case 'magicSquare3':
        return 'Cuadrado mágico 3×3';
      case 'magicSquare4':
        return 'Cuadrado mágico 4×4 (constante 34)';
      case 'mapColoring':
        return 'Coloración de mapa (K4)';
      case 'mapColoringAustralia':
        return 'Coloración de mapa — Australia (3 colores)';
      case 'mapColoringGermany':
        return 'Coloración de mapa — Alemania (requiere 4 colores)';
      case 'orderedTriples':
        return 'Tripletes ordenados que suman 20';
      case 'equalSumSplit':
        return 'Partición de suma igual';
      case 'coinChangeMin':
        return 'Cambio de monedas (minimizar piezas)';
      case 'knapsack':
        return 'Mochila 0/1 (maximizar el valor)';
      case 'productionPlanning':
        return 'Planificación de producción (maximizar el beneficio)';
      case 'assignmentMinCost':
        return 'Problema de asignación (minimizar el coste)';
      case 'transportation':
        return 'Problema de transporte (coste mínimo)';
      case 'schedulingMakespan':
        return 'Planificación — minimizar el makespan';
      case 'cumulativeScheduling':
        return 'Planificación acumulativa — capacidad 2';
      case 'rcpsp':
        return 'RCPSP — equipo + equipamiento';
      case 'logicGrid':
        return 'Rejilla lógica — deducción';
      case 'nurseRostering':
        return 'Turnos de enfermería (patrones)';
      case 'chromaticNumber':
        return 'Número cromático (menos colores)';
      case 'menuPairing':
        return 'Combinaciones de menú (tabla)';
      case 'packing':
        return 'Empaquetado 2D (disposición diffN)';
      case 'deliveryRoute':
        return 'Ruta de reparto (circuit / TSP)';
      case 'shiftPrefs':
        return 'Preferencias de turno (soft / MaxCSP)';
      case 'committee':
        return 'Selección de comité (variables de conjunto)';
    }
    return id;
  }

  @override
  String get constraintsFlatZincIntro =>
      'Pegue un modelo FlatZinc (típicamente generado por mzn2fzn '
      'a partir de una fuente MiniZinc). El solver devuelve la '
      'salida estándar FlatZinc: líneas `nombre = valor;` por cada '
      'anotación `:: output_var`, terminadas con `----------`, '
      'seguidas de `==========` tras la última solución.';
  @override
  String get constraintsFlatZincInputLabel => 'Código fuente FlatZinc';
  @override
  String get constraintsFlatZincAllSolutions => 'Todas las soluciones';
  @override
  String get constraintsFlatZincFirstSolution => 'Primera solución';
  @override
  String get constraintsFlatZincExhaustiveOne => '1 solución (exhaustivo)';
  @override
  String constraintsFlatZincExhaustiveN(int n) => '$n soluciones (exhaustivo)';
  @override
  String get constraintsFlatZincUnsatisfiable => 'Insatisfacible';
  @override
  String constraintsFlatZincExampleTitle(String id) {
    switch (id) {
      case 'nqueens4':
        return '4 reinas';
      case 'binPacking':
        return 'Bin packing (3 objetos, 2 cajas)';
    }
    return id;
  }

  @override
  String get constraintsExplainFailure => 'Explicar el fallo';
  @override
  String get constraintsExplainHeader => 'Conflicto mínimo (QuickXplain)';
  @override
  String get constraintsExplainSatisfiable =>
      'Sin conflicto — el modelo es en realidad satisfacible.';
  @override
  String constraintsExplainEntryCount(int n) =>
      n == 1 ? '1 restricción en conflicto' : '$n restricciones en conflicto';
  @override
  String constraintsExplainAltHeader(int n) =>
      'Otro conflicto mínimo ($n restricciones)';
  @override
  String get constraintsExportFlatZinc => 'Exportar como FlatZinc';
  @override
  String get constraintsVisualizeButton => 'Visualizar';
  @override
  String get constraintsCompareStrategies => 'Comparar estrategias';
  @override
  String get constraintsStrategyHeader =>
      'Comparación de estrategias de búsqueda';
  @override
  String get constraintsStrategyCol => 'Estrategia';
  @override
  String get constraintsStrategyDecisions => 'Decisiones';
  @override
  String get constraintsStrategyBacktracks => 'Retrocesos';
  @override
  String get constraintsStrategyPropagations => 'Propagaciones';
  @override
  String get constraintsStrategyIterations => 'Iteraciones';
  @override
  String get constraintsStrategyTime => 'Tiempo';
  @override
  String get constraintsStructureButton => 'Mostrar estructura';
  @override
  String constraintsStructureHeader(int vars, int constraints) =>
      'Red de restricciones · $vars variables · $constraints restricciones';
  @override
  String constraintsColorGraphHeader(int nodes, int colours) =>
      'Coloración de grafo · $nodes nodos · $colours colores';
  @override
  String get constraintsTraceHeader => 'Traza de propagación';
  @override
  String get constraintsTraceIntro =>
      'Recorre el solucionador paso a paso: cada decisión, cada valor '
      'eliminado de un dominio por una restricción, cada callejón sin '
      'salida y cada retroceso.';
  @override
  String constraintsTraceStepCounter(int current, int total) =>
      'Paso $current / $total';
  @override
  String get constraintsTraceInitial =>
      'Dominios iniciales — antes de toda búsqueda.';
  @override
  String constraintsTraceDecision(String variable, int value) =>
      'Decisión: probar $variable = $value';
  @override
  String constraintsTracePrune(String values, String variable, String cause) =>
      'Eliminar $values de $variable — $cause';
  @override
  String constraintsTraceWipeout(String variable, String cause) =>
      'Callejón sin salida: dominio de $variable vaciado — $cause';
  @override
  String get constraintsTraceBacktrack =>
      'Retroceso — deshacer la última decisión y probar otro valor.';
  @override
  String constraintsTraceBackjump(int from, int to) =>
      'Salto atrás de la profundidad $from a la profundidad $to.';
  @override
  String get constraintsTraceSolutionStep =>
      'Solución — todas las variables asignadas.';
  @override
  String constraintsTraceStats(
          int decisions, int prunes, int wipeouts, int backtracks) =>
      'Decisiones $decisions · Podas $prunes · Callejones sin salida '
      '$wipeouts · Retrocesos $backtracks';
  @override
  String get constraintsTracePropagationOnly =>
      'Resuelto solo por propagación: no hizo falta decidir.';
  @override
  String get constraintsTraceTopConstraints =>
      'Restricciones que eliminaron más valores:';
  @override
  String constraintsTraceConstraintWork(
          int removed, int prunes, int wipeouts) =>
      '$removed valores · $prunes podas · $wipeouts callejones sin salida';
  @override
  String get constraintsMagicVisualizeHint =>
      'Visualizar reproduce cómo el solucionador construye un cuadrado: qué '
      'celda fija, qué podan las sumas y la regla todos-distintos, y dónde '
      'retrocede. Disponible para 3×3 y 4×4.';
  @override
  String get constraintsTraceSolved => 'Resuelto';
  @override
  String get constraintsTraceUnsat =>
      'Sin solución — espacio de búsqueda agotado';
  @override
  String constraintsTraceTruncatedNote(int n) =>
      'Traza limitada a $n pasos — la reproducción es un prefijo parcial.';
  @override
  String get constraintsTraceObjectiveNote =>
      'Se muestra la búsqueda de factibilidad; el objetivo se ignora.';
  @override
  String get constraintsTracePlay => 'Reproducir';
  @override
  String get constraintsTracePause => 'Pausa';
  @override
  String get constraintsTraceRestart => 'Reiniciar';
  @override
  String get constraintsTraceStepBack => 'Paso atrás';
  @override
  String get constraintsTraceStepForward => 'Paso adelante';
  @override
  String get constraintsExportedHeader => 'Traducción FlatZinc';

  @override
  String get constraintsDiophantineIntro =>
      'Declara variables enteras acotadas, lista las restricciones a '
      'satisfacer — el solver enumera todas las soluciones enteras '
      '(limitado a 100).';
  @override
  String get constraintsCryptarithmIntro =>
      'Introduce un puzzle de la forma `PALABRA1 + PALABRA2 = '
      'PALABRA3` (o `−` en vez de `+`). Cada letra es un dígito 0..9; '
      'los dígitos de cabecera no son cero; todas las letras llevan '
      'dígitos distintos.';
  @override
  String get constraintsVariablesLabel => 'Variables';
  @override
  String get constraintsVariablesHint =>
      'Una por línea, formato: name in min..max';
  @override
  String get constraintsConstraintsLabel => 'Restricciones';
  @override
  String get constraintsConstraintsHint =>
      'Una por línea. Comparaciones, aritmética, in/not-in conjuntos '
      'todos soportados.';
  @override
  String get constraintsCryptarithmInputLabel => 'Puzzle';
  @override
  String get constraintsSolveButton => 'Resolver';
  @override
  String get constraintsCancelButton => 'Cancelar';
  @override
  String get constraintsBadVarLine =>
      'No se pudo analizar la línea de variable. Esperado: '
      '`name in min..max`';
  @override
  String get constraintsNoSolutions => 'Sin soluciones.';
  @override
  String get constraintsCryptarithmFoundHeader => 'Asignación de dígitos';
  @override
  String constraintsSolutionsHeader(int n) =>
      n == 1 ? '1 solución' : '$n soluciones';
  @override
  String constraintsTruncatedHeader(int n) =>
      'Mostrando las primeras $n soluciones (existen más)';
  @override
  String get constraintsCopyResult => 'Copiar soluciones';
  @override
  String get constraintsCopiedToast => 'Copiado al portapapeles.';
  @override
  String constraintsOptimalHeader(num objective) =>
      'Óptimo: objetivo = $objective';

  @override
  String get clearSearchTooltip => 'Borrar búsqueda';

  @override
  String get helpModeEnableTooltip =>
      'Modo ayuda: toca cualquier control para ver una explicación';
  @override
  String get helpModeDisableTooltip => 'Salir del modo ayuda';
  @override
  String get keypadHelpLearnMore => 'Más información';
  @override
  String get historyHelpTitle => 'Cómo se calculó esto';
  @override
  String historyHelpComputedVia(String engine) => 'Calculado mediante $engine';
  @override
  String get historyHelpDirectEvaluation =>
      'Evaluación numérica directa — sin llamada simbólica.';
  @override
  String get historyHelpShowSteps => 'Mostrar pasos';

  @override
  String get moduleHelpTooltip => '¿Qué hace este módulo?';
  @override
  String moduleHelpTitle(ModuleHelpKind kind) {
    switch (kind) {
      case ModuleHelpKind.curveSketching:
        return 'Estudio de curvas';
      case ModuleHelpKind.planes:
        return 'Análisis de planos';
      case ModuleHelpKind.conicSections:
        return 'Cónicas';
      case ModuleHelpKind.triangle:
        return 'Triángulo';
      case ModuleHelpKind.statistics:
        return 'Estadística';
      case ModuleHelpKind.graphing3D:
        return 'Gráficos 3D';
      case ModuleHelpKind.scene3D:
        return 'Escena 3D';
      case ModuleHelpKind.constraints:
        return 'Restricciones';
      case ModuleHelpKind.sudoku:
        return 'Sudoku';
      case ModuleHelpKind.notepad:
        return 'Bloc de notas';
    }
  }

  @override
  String moduleHelpDescription(ModuleHelpKind kind) {
    switch (kind) {
      case ModuleHelpKind.curveSketching:
        return 'Análisis completo de una función de una variable f(x): '
            'dominio, intersecciones, derivada y puntos críticos, '
            'extremos, puntos de inflexión, asíntotas y un croquis.';
      case ModuleHelpKind.planes:
        return 'Analiza planos 3D dados en forma cartesiana '
            '(ax + by + cz = d) o paramétrica (punto + dos vectores '
            'directores). Calcula el vector normal, las intersecciones '
            'con los ejes y las relaciones entre planos.';
      case ModuleHelpKind.conicSections:
        return 'Clasifica una cónica general '
            'Ax² + Bxy + Cy² + Dx + Ey + F = 0 como elipse, hipérbola, '
            'parábola o degenerada, y obtiene centro, ejes, focos y '
            'excentricidad. Usa el discriminante B² − 4AC para la '
            'clasificación.';
      case ModuleHelpKind.triangle:
        return 'Introduzca tres de los lados a, b, c y los ángulos A, B, C, al '
            'menos uno de ellos un lado. Los demás aparecen en los campos '
            'vacíos, con un dibujo, el área, las alturas y los radios. Los '
            'ángulos están en grados y son opuestos al lado de su letra. Si '
            'hay dos triángulos posibles, se pueden elegir ambos.';
      case ModuleHelpKind.statistics:
        return 'Estadística descriptiva (media, mediana, varianza, …), '
            'regresión lineal con R² y residuos, distribuciones normal '
            'y binomial con PDF / CDF / cuantiles, y pruebas de '
            'hipótesis: t de Welch, t pareada, ANOVA de un factor, '
            'chi-cuadrado de bondad de ajuste e independencia, prueba '
            'exacta de Fisher, prueba de los rangos con signo de '
            'Wilcoxon y prueba de signos. Las pruebas devuelven el '
            'estadístico, el valor p y (si procede) un intervalo de '
            'confianza al α elegido.';
      case ModuleHelpKind.graphing3D:
        return 'Representa z = f(x, y) como una superficie alámbrica '
            'rotable. Arrastra para rotar; pellizca / desplaza para '
            'hacer zoom. La acción de remuestreo reconstruye la malla '
            'al nivel de zoom actual para que el detalle siga a la '
            'distancia de la cámara.';
      case ModuleHelpKind.scene3D:
        return 'Renderiza varios objetos 3D juntos — planos, rectas, '
            'esferas y cuádricas — en una escena compartida. Útil para '
            'visualizar intersecciones (por ejemplo dos planos que se '
            'encuentran en una recta) y para construir argumentos '
            'geométricos paso a paso.';
      case ModuleHelpKind.constraints:
        return 'Resuelve problemas combinatorios: ecuaciones '
            'diofánticas (soluciones enteras de ax + by = c), '
            'criptaritmos (estilo SEND + MORE = MONEY), un pequeño DSL '
            'de programación con restricciones de dominio finito '
            '(`allDifferent`, `noOverlap`, `cumulative`, `minimize` / '
            '`maximize`) y una pestaña FlatZinc para problemas '
            'escritos en el formato intermedio MiniZinc.';
      case ModuleHelpKind.sudoku:
        return 'Resuelve puzzles 4×4 y 9×9, incluidas las variantes '
            'X (diagonal), Killer (sumas de jaulas) y Disjoint-Groups. '
            'El solucionador paso a paso muestra el árbol de búsqueda, '
            'permitiendo ver cómo el motor reduce los candidatos. Los '
            'niveles de pista exponen la respuesta de la siguiente '
            'celda o una justificación lógica.';
      case ModuleHelpKind.notepad:
        return 'Cada línea se calcula mientras escribes; el resultado está a la derecha.\n'
            '`renta = 950 €` Un valor con nombre para las líneas siguientes\n'
            '`renta * 12` Se actualiza cuando cambia el valor\n'
            '`Ans / 3` El resultado de la línea anterior\n'
            '`suma` Suma las líneas anteriores hasta una línea vacía\n'
            '`Cena: 48 € + 15%` Las palabras antes de los dos puntos son una etiqueta\n'
            '`# Viaje` Un título que pliega lo que sigue\n'
            '`12 * 3 // nota` Un comentario\n'
            '`use Budget` Los nombres de otro documento\n'
            '`fzn: …` Resuelve un modelo FlatZinc';
    }
  }

  @override
  String get workedExamplesTitle => 'Ejemplos resueltos';
  @override
  String get workedExamplesSearchHint => 'Buscar ejemplos…';
  @override
  String get workedExamplesEmpty => 'Ningún ejemplo coincide con el filtro.';
  @override
  String get workedExamplesCopy => 'Copiar expresión';
  @override
  String get workedExamplesCopied =>
      'Copiado al portapapeles. Pega en la calculadora para probarlo.';
  @override
  String get workedExamplesInsert => 'Insertar en la calculadora';
  @override
  String get workedExamplesCatAll => 'Todos';
  @override
  String get workedExamplesCatCalculus => 'Cálculo';
  @override
  String get workedExamplesCatAlgebra => 'Álgebra';
  @override
  String get workedExamplesCatLinearAlgebra => 'Álgebra lineal';
  @override
  String get workedExamplesCatNumberTheory => 'Teoría de números';
  @override
  String get workedExamplesCatStatistics => 'Estadística';
  @override
  String get workedExamplesCatUnits => 'Unidades';
  @override
  String get workedExamplesCatConstraints => 'Restricciones';
  @override
  String? workedExampleTitle(String id) {
    switch (id) {
      case 'dsolveSecondOrder':
        return 'EDO lineal de segundo orden';
      case 'dsolveSeparable':
        return 'EDO separable de primer orden';
      case 'taylorSine':
        return 'Serie de Taylor del seno';
      case 'rationalLogIntegral':
        return 'Integral logarítmica (Rothstein–Trager)';
      case 'quadraticInequality':
        return 'Inecuación cuadrática';
      case 'piecewiseSelect':
        return 'Selección por tramos';
      case 'linsolveSystem':
        return 'Resolver un sistema lineal';
      case 'killerSudoku':
        return 'Killer Sudoku (9×9)';
      case 'constraintEditor':
        return 'Editor de restricciones libres';
      case 'dslMagicSquare':
        return 'Cuadrado mágico 3×3 (DSL)';
      case 'dslMapColoring':
        return 'Coloración de mapa K4 (DSL)';
      case 'dslOrderedTriples':
        return 'Tripletes ordenados que suman 20 (DSL)';
      case 'dslMapColoringAustralia':
        return 'Coloración de mapa — Australia, 3 colores (DSL)';
      case 'dslMapColoringGermany':
        return 'Coloración de mapa — Alemania, requiere 4 colores (DSL)';
      case 'dslKnapsack':
        return 'Mochila 0/1 — maximizar el valor (DSL)';
      case 'dslTransportation':
        return 'Problema de transporte — coste mínimo (DSL)';
      case 'dslCoinChange':
        return 'Cambio de monedas — minimizar piezas (DSL)';
      case 'dslSchedulingMakespan':
        return 'Planificación mono-máquina — minimizar el makespan (DSL)';
      case 'dslCumulativeScheduling':
        return 'Planificación paralela — cumulative (DSL)';
      case 'dslRcpsp':
        return 'Planificación de proyecto RCPSP — dos recursos (DSL)';
      case 'cryptSendMoreMoney':
        return 'Criptoaritmo — SEND + MORE = MONEY';
      case 'derivPoly':
        return 'Derivada de un polinomio';
      case 'chainRule':
        return 'Ejemplo de la regla de la cadena';
      case 'integralByParts':
        return 'Integral indefinida por partes';
      case 'definiteIntegral':
        return 'Integral definida';
      case 'sinxOverX':
        return 'Límite en una singularidad evitable';
      case 'partialFractions':
        return 'Fracciones parciales';
      case 'quadraticFormula':
        return 'Fórmula cuadrática';
      case 'factorCubic':
        return 'Factorizar un polinomio';
      case 'expandBinomial':
        return 'Desarrollar un binomio';
      case 'simplifyRational':
        return 'Simplificar una expresión racional';
      case 'polyGcdShared':
        return 'MCD de polinomios';
      case 'polyDiscriminantCubic':
        return 'Discriminante de un polinomio';
      case 'polyFactorMod':
        return 'Factorización módulo p';
      case 'matrixDet':
        return 'Determinante de una matriz';
      case 'matrixInverse':
        return 'Inversa de una matriz';
      case 'rref':
        return 'Forma escalonada reducida por filas';
      case 'factorial100':
        return 'Factorial — entero exacto';
      case 'fibonacci50':
        return 'Número de Fibonacci';
      case 'gcdEuclid':
        return 'MCD por Euclides';
      case 'isprime':
        return 'Test de primalidad (n pequeño)';
      case 'piPrecision':
        return 'π con 100 dígitos';
      case 'ePrecision':
        return 'e con 50 dígitos';
      case 'factorint360':
        return 'Factorización en primos';
      case 'nextprime1000':
        return 'Primo siguiente después de 1000';
      case 'mersenneM31':
        return 'Primo de Mersenne M31';
      case 'divisors12':
        return 'Todos los divisores';
      case 'eulerTotient':
        return 'Función φ de Euler';
      case 'modpowCrypto':
        return 'Exponenciación modular';
      case 'contFracPi':
        return 'Fracción continua de π';
      case 'zetaBasel':
        return 'Zeta de Riemann — el problema de Basilea';
      case 'gammaHalf':
        return 'Gamma en un semientero';
      case 'evalfLn10':
        return 'evalf de precisión arbitraria';
      case 'besselJZero':
        return 'Función de Bessel';
      case 'cevalfPow':
        return 'Alta precisión compleja';
      case 'booleanIsprimeAnd':
        return 'Primo y acotado';
      case 'booleanEqualityFold':
        return 'Evaluación de igualdad';
      case 'booleanNotPrime':
        return 'Negación';
      case 'booleanOrChain':
        return 'Disyunción sobre comparaciones';
      case 'booleanIfFold':
        return 'Evaluación condicional';
      case 'compoundInterest':
        return 'Interés compuesto';
      case 'zScore':
        return 'Consulta de puntuación Z';
      case 'statsHypothesisTests':
        return 'Espacio de pruebas de hipótesis';
      case 'statsWelchTwoSample':
        return 't de dos muestras de Welch (rellenado)';
      case 'statsAnovaThreeGroups':
        return 'ANOVA de un factor (rellenada)';
      case 'statsChiSquareGof':
        return 'Chi-cuadrado de bondad de ajuste (rellenado)';
      case 'unitConversion':
        return 'Conversión de unidades en línea';
      case 'compositeDim':
        return 'Aritmética con dimensiones compuestas';
    }
    return additionalWorkedExampleTitle('es', id);
  }

  @override
  String? workedExampleDescription(String id) {
    switch (id) {
      case 'dsolveSecondOrder':
        return 'y\'\' + 3y\' + 2y = 0 mediante las raíces características −1, −2.';
      case 'dsolveSeparable':
        return 'y\' = x·y se separa en ∫dy/y = ∫x dx → C·e^(x²/2).';
      case 'taylorSine':
        return 'sin(x) alrededor de 0 hasta 7 términos — potencias impares, (−1)^k/(2k+1)!.';
      case 'rationalLogIntegral':
        return '∫ (3x² + 1)/(x³ + x + 1) dx = log(x³ + x + 1) — el numerador es la derivada del denominador.';
      case 'quadraticInequality':
        return 'resolver x² − 4 > 0 → x < −2 ∨ x > 2 (análisis de signo entre las raíces).';
      case 'piecewiseSelect':
        return 'piecewise(cond, val, …) elige la primera rama verdadera — base de las funciones définies par morceaux.';
      case 'linsolveSystem':
        return 'x + y = 3, x − y = 1 → x = 2, y = 1 (linsolve simbólico exacto).';
      case 'killerSudoku':
        return 'Abre el módulo Sudoku precargado con la cuadrícula 9×9 Killer.';
      case 'constraintEditor':
        return 'Abre el módulo Restricciones — declara variables, agrega restricciones, resuelve.';
      case 'dslMagicSquare':
        return 'Carga el programa de 9 variables del cuadrado mágico en el editor DSL.';
      case 'dslMapColoring':
        return 'Carga una coloración K4 con 3 colores — intencionalmente infactible para mostrar la ruta «sin soluciones».';
      case 'dslOrderedTriples':
        return 'Carga un programa DSL que enumera (a, b, c) con a < b < c y a + b + c = 20.';
      case 'dslMapColoringAustralia':
        return 'Carga el mapa de Australia de 7 regiones (Russell & Norvig). Bastan tres colores; la solución se muestra como mapa coloreado.';
      case 'dslMapColoringGermany':
        return 'Carga los 16 Bundesländer de Alemania. A diferencia de Australia, este mapa necesita cuatro colores (una rueda de 5 en Turingia) — cambia el dominio a 1..3 para volverlo insatisfacible.';
      case 'dslKnapsack':
        return 'Carga una mochila 0/1 de cuatro objetos acotada por peso; `maximize` devuelve el subconjunto de valor óptimo.';
      case 'dslTransportation':
        return 'Carga un problema de transporte equilibrado (2 almacenes → 3 clientes, oferta = demanda); `minimize` devuelve el plan de envío de coste mínimo.';
      case 'dslCoinChange':
        return 'Carga un programa DSL que paga 17 ¢ con el menor número de monedas de {1, 5, 10, 25} mediante `minimize`.';
      case 'dslSchedulingMakespan':
        return 'Carga un programa DSL que planifica tres tareas (duraciones 4/3/2) en una máquina con `noOverlap` y minimiza el makespan.';
      case 'dslCumulativeScheduling':
        return 'Carga un programa DSL que planifica tres tareas sobre un recurso de capacidad 2 con `cumulative` y minimiza el makespan.';
      case 'dslRcpsp':
        return 'Carga un programa DSL con dos restricciones `cumulative` paralelas (equipo + equipamiento, capacidad 3 cada una) sobre cuatro tareas; minimiza el makespan.';
      case 'cryptSendMoreMoney':
        return 'Abre la pestaña Criptoaritmo con el puzle clásico: cada letra es un dígito distinto 0–9 (sin ceros a la izquierda). Solución única 9567 + 1085 = 10652.';
      case 'derivPoly':
        return 'd/dx de x³ − 4x + 7 en cualquier x.';
      case 'chainRule':
        return 'd/dx de sin(x²) — regla de la cadena sobre el x² interior.';
      case 'integralByParts':
        return '∫ x·sin(x) dx — toma u = x, dv = sin(x) dx.';
      case 'definiteIntegral':
        return '∫₀¹ x² dx = 1/3 por el teorema fundamental.';
      case 'sinxOverX':
        return 'lim x→0 sin(x)/x = 1 (el clásico).';
      case 'partialFractions':
        return '∫ 1/(x² − 1) dx por el método de cobertura en x = ±1.';
      case 'quadraticFormula':
        return 'Resuelve 2x² + 5x − 3 = 0 mediante el discriminante.';
      case 'factorCubic':
        return 'Factoriza x³ − 8 — suma/diferencia de cubos.';
      case 'expandBinomial':
        return 'Desarrolla (x + 2)⁵ — triángulo de Pascal.';
      case 'simplifyRational':
        return 'Reduce (x² − 4)/(x − 2) a su forma más simple.';
      case 'polyGcdShared':
        return 'polygcd(x² − 1, x² − 2x + 1) — el factor común x − 1.';
      case 'polyDiscriminantCubic':
        return 'polydiscriminant(x³ − 2) — distinto de cero ⇒ raíces '
            'distintas.';
      case 'polyFactorMod':
        return 'polyfactor(x⁴ + 1, mod=2) — irreducible sobre ℚ, '
            '(x + 1)⁴ sobre 𝔽₂.';
      case 'matrixDet':
        return 'det de una 3×3 — desarrollo de Laplace o reducción.';
      case 'matrixInverse':
        return 'Inversa de una 2×2 — A⁻¹ = adj(A)/det(A).';
      case 'rref':
        return 'rref de un sistema 2×3 aumentado.';
      case 'factorial100':
        return '100! — 158 dígitos, conservados en modo entero exacto.';
      case 'fibonacci50':
        return 'fib(50) — recurrencia hasta un término grande.';
      case 'gcdEuclid':
        return 'gcd(252, 105) — la recurrencia original.';
      case 'isprime':
        return 'isprime(2027) — división de prueba rápida.';
      case 'piPrecision':
        return 'pi(100) — constante de alta precisión vía MPFR.';
      case 'ePrecision':
        return 'e(50) — misma canalización MPFR que pi(N).';
      case 'factorint360':
        return 'factorint(360) → 2³ · 3² · 5 con superíndices Unicode.';
      case 'nextprime1000':
        return 'nextprime(1000) — respaldado por FLINT vía SymEngine ntheory.';
      case 'mersenneM31':
        return 'factorint(2^31 − 1) — confirma el octavo primo de '
            'Mersenne como factor único.';
      case 'divisors12':
        return 'divisors(12) → 1, 2, 3, 4, 6, 12 — derivado de la '
            'factorización en primos.';
      case 'eulerTotient':
        return 'totient(36) — cantidad de restos coprimos con 36.';
      case 'modpowCrypto':
        return 'modpow(2, 100, 1000000007) — el núcleo de RSA / '
            'Diffie-Hellman.';
      case 'contFracPi':
        return 'cfrac(pi, 10) — el desarrollo [3; 7, 15, 1, 292, …] '
            'detrás de 355/113.';
      case 'zetaBasel':
        return 'zeta(2) — el ζ(2) = π²/6 ≈ 1,6449 de Euler.';
      case 'gammaHalf':
        return 'gamma(0.5) — Γ(½) = √π ≈ 1,7725.';
      case 'evalfLn10':
        return 'evalf(ln(10), 50) — cualquier expresión con 50 cifras.';
      case 'besselJZero':
        return 'besselj(0, 1) — J₀(1) ≈ 0,7652, mediante MPFR. Dibuja '
            'besselj(0, x).';
      case 'cevalfPow':
        return 'cevalf((1+I)^10, 20) — (1+i)¹⁰ = 32i, mediante MPC.';
      case 'booleanIsprimeAnd':
        return 'isprime(17) y 17 < 20 — ambas cláusulas son verdaderas, '
            'así que la conjunción es verdadera.';
      case 'booleanEqualityFold':
        return '2 == 2 — operandos constantes se reducen a verdadero.';
      case 'booleanNotPrime':
        return 'not isprime(15) — 15 = 3·5, por lo que el resultado '
            'es verdadero.';
      case 'booleanOrChain':
        return '(5 > 3) o (1 == 2) — la primera cláusula es verdadera, '
            'así que la disyunción entera es verdadera.';
      case 'booleanIfFold':
        return 'if(isprime(7), 100, 200) — la condición se reduce a '
            'verdadero, por lo que gana la rama then.';
      case 'compoundInterest':
        return '1000 € al 5 % durante 10 años, capitalización anual.';
      case 'zScore':
        return 'Ve a la pantalla Estadística → Distribuciones para '
            'calcular Φ(1,96) ≈ 0,975.';
      case 'statsHypothesisTests':
        return 'Abre el módulo Estadística directamente en la pestaña '
            'Pruebas — t de una muestra, t de dos muestras (Welch), '
            'pareada, ANOVA, chi-cuadrado y Wilcoxon — con datos de '
            'ejemplo precargados.';
      case 'statsWelchTwoSample':
        return 'Abre la pestaña Pruebas en la t de dos muestras de Welch con '
            'dos grupos de varianzas desiguales ya introducidos.';
      case 'statsAnovaThreeGroups':
        return 'Abre la pestaña Pruebas en la ANOVA de un factor con tres '
            'grupos separados ya introducidos.';
      case 'statsChiSquareGof':
        return 'Abre la pestaña Pruebas en el chi-cuadrado de bondad de '
            'ajuste con frecuencias observadas ya introducidas frente a una '
            'distribución uniforme.';
      case 'unitConversion':
        return '100 km/h convertido a mph — analizador inline V2.';
      case 'compositeDim':
        return '100 m / 10 s da una velocidad en m/s — analizador V5.';
    }
    return additionalWorkedExampleDescription('es', id);
  }

  // Round 100: ES function-reference prose.
  @override
  String? functionRefDescription(String id) {
    switch (id) {
      case 'solve':
        return "Resuelve simbólicamente una ecuación para una variable; "
            "devuelve una lista de soluciones.";
      case 'expand':
        return "Desarrolla productos y potencias en una suma de monomios.";
      case 'simplify':
        return "Agrupa términos semejantes, cancela factores comunes y "
            "aplica las identidades algebraicas habituales.";
      case 'factor':
        return "Factoriza un polinomio sobre los racionales en factores "
            "irreducibles.";
      case 'diff':
        return "Derivada primera simbólica respecto a una variable.";
      case 'integrate':
        return "Integral indefinida (3 argumentos) o integral definida "
            "(5 argumentos) con respaldo numérico.";
      case 'subst':
        return "Sustituye cada aparición libre de `variable` en `expression` "
            "por `value`. También disponible como `substitute(...)`.";
      case 'limit':
        return "Límite numérico cuando `variable` tiende a `point`. `point` "
            "puede ser un valor finito o `oo` / `-oo`.";
      case 'gcd':
        return "Máximo común divisor (MCD) de dos enteros o polinomios.";
      case 'lcm':
        return "Mínimo común múltiplo (mcm) de dos enteros o polinomios.";
      case 'polygcd':
        return "Máximo común divisor mónico de dos polinomios de una variable "
            "sobre ℚ.";
      case 'polydiv':
        return "División polinómica de `p ÷ q` sobre ℚ. Devuelve el cociente "
            "y el resto.";
      case 'polyresultant':
        return "Resultante Res(p, q) — cero exactamente cuando `p` y `q` "
            "comparten un factor no constante.";
      case 'polydiscriminant':
        return "Discriminante de un polinomio de una variable (grado ≥ 1) — "
            "cero exactamente cuando `p` tiene una raíz múltiple.";
      case 'polyfactor':
        return "Factoriza un polinomio de una variable sobre el cuerpo finito "
            "𝔽ₖ (k primo) en factores irreducibles mónicos. Para factorizar "
            "sobre ℚ usa `factor`.";
      case 'gamma':
        return "La función Gamma Γ(x) — la extensión continua de (x − 1)! a "
            "los reales y al plano complejo.";
      case 'zeta':
        return "La función zeta de Riemann ζ(s) = Σ 1/nˢ y su prolongación "
            "analítica.";
      case 'erf':
        return "La función error erf(x) = (2/√π) ∫₀ˣ e^(−t²) dt — central "
            "para la distribución normal.";
      case 'lambertw':
        return "La función W de Lambert — la inversa de x·eˣ, tal que "
            "W(x)·e^(W(x)) = x.";
      case 'beta':
        return "La función Beta B(a, b) = Γ(a)·Γ(b) / Γ(a + b).";
      case 'besselj':
        return "Función de Bessel de primera especie Jₙ(x) — orden entero "
            "n, x real. Graficable.";
      case 'bessely':
        return "Función de Bessel de segunda especie Yₙ(x) (función de "
            "Weber) — orden entero n, x real > 0. Graficable.";
      case 'factorial':
        return "Factorial entero exacto. Los `n` pequeños usan el `BigInt` "
            "de Dart; los `n` grandes se delegan en SymEngine.";
      case 'fibonacci':
        return "n-ésimo número de Fibonacci. `fib(n)` es el alias corto.";
      case 'taylor':
        return "Polinomio de Taylor/Maclaurin de f en el punto de "
            "desarrollo x0 (0 por defecto), truncado tras n términos (6 por "
            "defecto). Series de SymEngine con FLINT; en nativo y en la web.";
      case 'linsolve':
        return "Resuelve un sistema de ecuaciones. Escriba simplemente "
            "\"x + y = 3, x - y = 1\", o nombre las incógnitas tras las "
            "ecuaciones separadas por \";\". En nativo y en la web.";
      case 'extrema':
        return 'Los puntos más altos y más bajos de una curva en su entorno.';
      case 'inflection':
        return 'Donde una curva cambia el lado hacia el que se dobla.';
      case 'domain':
        return 'Los números para los que una expresión tiene un valor.';
      case 'tangent':
        return 'La recta que toca una curva en un punto.';
      case 'valuerange':
        return 'Las alturas que alcanza una curva.';
      case 'asymptotes':
        return 'Las rectas a las que una curva se acerca cada vez más.';
      case 'period':
        return 'La distancia más corta tras la que una curva se repite.';
      case 'symmetry':
        return 'Si una función es par, impar o ninguna de las dos.';
      case 'areabetween':
        return 'El área entre dos curvas, entre sus intersecciones o de a a b.';
      case 'arclength':
        return 'La longitud de una curva entre dos puntos.';
      case 'implicitdiff':
        return 'La pendiente dy/dx de una curva descrita por una ecuación en x e y.';
      case 'gradient':
        return 'Las derivadas de una función respecto a cada una de sus variables.';
      case 'solvewithin':
        return 'Las soluciones de una ecuación entre dos límites.';
      case 'apart':
        return 'Escribe una fracción de polinomios como suma de fracciones simples.';
      case 'dsolve':
        return "Resuelve una EDO exactamente. Segundo orden: lineal de "
            "coeficientes constantes (homogénea + coeficientes indeterminados). "
            "Primer orden: separable, lineal (factor integrante), Bernoulli "
            "y exacta (M dx + N dy = 0 con el potencial implícito "
            "F(x, y) = C1).";
      case 'isprime':
        return "Test de primalidad probabilístico sobre enteros.";
      case 'nextprime':
        return "El menor número primo estrictamente mayor que `n`.";
      case 'prevprime':
        return "El mayor número primo estrictamente menor que `n`. Error si "
            "no existe tal primo (p. ej. `prevprime(2)`).";
      case 'factorint':
        return "Factorización en primos con la forma `p₁^e₁ · p₂^e₂ · …` con "
            "exponentes en superíndice Unicode.";
      case 'divisors':
        return "Todos los divisores positivos de `n`, ordenados de menor a "
            "mayor y separados por comas.";
      case 'totient':
        return "Función φ de Euler φ(n): la cantidad de enteros en 1..n "
            "coprimos con `n`.";
      case 'modpow':
        return "Exponenciación modular `aᵉ mod m`. Un exponente negativo usa "
            "el inverso modular de `a` (cuando existe).";
      case 'modinv':
        return "Inverso modular `a⁻¹ mod m` mediante el algoritmo de Euclides "
            "extendido. Error cuando `mcd(a, m) ≠ 1`.";
      case 'jacobi':
        return "Símbolo de Jacobi (a/n) ∈ {−1, 0, 1} para `n` impar positivo; "
            "generaliza el símbolo de Legendre.";
      case 'cfrac':
        return "Desarrollo en fracción continua `[a₀; a₁, …]` de `x` con `n` "
            "términos. `x` puede ser `pi` / `e` / `EulerGamma` / `sqrt(2)`, "
            "un racional `p/q` o un decimal.";
      case 'convergent':
        return "El k-ésimo convergente `p/q` de la fracción continua de `x` — "
            "una mejor aproximación racional para el tamaño de su "
            "denominador.";
      case 'pi_precision':
        return "π con N cifras decimales mediante MPFR; devuelve la cadena "
            "de dígitos en bruto.";
      case 'e_precision':
        return "Número de Euler e con N cifras decimales mediante MPFR.";
      case 'sqrt_precision':
        return "Raíz cuadrada del entero `k` con N cifras decimales mediante "
            "MPFR. La forma de dos argumentos elige la vía de alta "
            "precisión.";
      case 'eulergamma_precision':
        return "Constante de Euler-Mascheroni γ ≈ 0,5772… con N cifras "
            "decimales mediante MPFR.";
      case 'evalf':
        return "Evalúa cualquier expresión real con N cifras decimales "
            "mediante MPFR — el valor numérico de precisión arbitraria de "
            "`expr`.";
      case 'cevalf':
        return "Evaluación compleja de precisión arbitraria — como `evalf` "
            "pero conserva la parte imaginaria, devolviendo `a + b·I` con N "
            "cifras mediante MPC.";
      case 'matrix_literal':
        return "Literal de matriz: una lista de filas, cada fila una lista "
            "de expresiones de celda. Las celdas pueden ser números, "
            "fracciones o simbólicas.";
      case 'det':
        return "Determinante de una matriz cuadrada. Devuelve un escalar "
            "simbólico.";
      case 'inv':
        return "Inversa de una matriz cuadrada no singular. Error cuando "
            "`det = 0`.";
      case 'transpose':
        return "Transpuesta: intercambia filas y columnas. Funciona con "
            "matrices rectangulares.";
      case 'rref':
        return "Forma escalonada reducida por filas mediante eliminación de "
            "Gauss-Jordan. Funciona sobre entradas simbólicas/racionales.";
      case 'matrix_arithmetic':
        return "Suma/resta elemento a elemento y multiplicación de matrices "
            "sobre literales `Matrix(...)`.";
      case 'eigenvalues':
        return "Valores propios de una matriz cuadrada numérica mediante el "
            "algoritmo QR. Devuelve también valores propios complejos.";
      case 'eigenvectors':
        return "Cada valor propio de una matriz cuadrada numérica con su "
            "vector propio. Solo para valores propios reales.";
      case 'mean':
        return "Media aritmética de una muestra como lista de números. "
            "Disponible en la pestaña «Estadística descriptiva» del módulo de "
            "Estadística, junto a los estadísticos habituales.";
      case 'one_sample_t':
        return "Prueba t para una muestra: ¿difiere la media muestral de una "
            "media poblacional supuesta μ₀? Da t, df = n−1 y un valor p "
            "bilateral.";
      case 'welch_t':
        return "Prueba t de dos muestras con varianzas desiguales "
            "(Welch-Satterthwaite). Opción robusta por defecto cuando los dos "
            "grupos pueden tener dispersiones distintas.";
      case 'paired_t':
        return "Prueba t para muestras pareadas sobre las diferencias "
            "intrasujeto frente a μ₀ = 0. Se usa cuando las mismas unidades "
            "se miden dos veces (antes/después).";
      case 'anova_1':
        return "Análisis de varianza (ANOVA) de un factor sobre K grupos "
            "independientes. Contrasta si difieren las medias de los grupos; "
            "da un estadístico F y un valor p.";
      case 'chi2_goodness':
        return "Prueba de bondad de ajuste chi-cuadrado: ¿los recuentos "
            "observados coinciden con una distribución supuesta?";
      case 'chi2_independence':
        return "Prueba de independencia chi-cuadrado sobre una tabla de "
            "contingencia: ¿son independientes dos variables categóricas?";
      case 'fisher_exact':
        return "Prueba exacta de Fisher sobre una tabla de contingencia 2×2. "
            "Valor p hipergeométrico exacto, sin aproximación para muestras "
            "grandes.";
      case 'wilcoxon':
        return "Prueba de suma de rangos de Wilcoxon / U de "
            "Mann-Whitney: prueba no paramétrica de dos muestras sobre "
            "rangos. Robusta ante datos no normales.";
      case 'sign_test':
        return "Prueba de los signos para muestras pareadas: prueba no "
            "paramétrica basada en la mediana de las diferencias pareadas. "
            "Cuenta cuántas veces `después > antes`.";
      case 'linreg':
        return "Regresión lineal por mínimos cuadrados y = a·x + b sobre datos "
            "pareados (x, y). Da la pendiente, la ordenada en el origen y el "
            "coeficiente de determinación R².";
      case 'normal_dist':
        return "Distribución normal (gaussiana) N(μ, σ): probabilidad "
            "acumulada P(X ≤ x) y el cuantil (función de distribución inversa) "
            "para una probabilidad p dada.";
      case 'binomial_dist':
        return "Distribución binomial B(n, p) sobre n ensayos independientes "
            "con probabilidad de éxito p: media n·p, varianza n·p·(1−p), la "
            "masa puntual P(X = k) y la acumulada P(X ≤ k).";
      case 'vars':
        return "Declara las variables de decisión enteras y su dominio. "
            "Siempre la primera línea de un programa DSL de CrispMath.";
      case 'all_different':
        return "Restricción global «todos los valores distintos dos a dos». "
            "La restricción estrella de PPC: propagación mucho más fuerte que "
            "n·(n-1)/2 cláusulas `!=` dos a dos.";
      case 'no_overlap':
        return "Planificación disyuntiva: tareas con variables de inicio "
            "dadas y duraciones fijas no pueden solaparse en el tiempo en una "
            "misma máquina.";
      case 'cumulative':
        return "Planificación acumulativa sobre un recurso renovable de "
            "capacidad fija. Cada tarea tiene una duración y una demanda de "
            "recurso propia.";
      case 'minimize':
        return "Objetivo: minimizar una expresión lineal sobre las variables "
            "de decisión. Combínalo con restricciones para resolver PSR de "
            "optimización.";
      case 'maximize':
        return "Objetivo: maximizar una expresión lineal. Imagen especular "
            "de `minimize`: la misma ramificación y acotación, en sentido "
            "opuesto.";
      case 'at_least':
        return 'Al menos k de las condiciones `nombre=valor` dadas deben cumplirse. Cada condición se reifica a booleano y su suma se acota inferiormente.';
      case 'poly_fit':
        return 'Regresión polinómica por mínimos cuadrados y = c₀ + c₁x + … + c_d·xᵈ de un grado d elegido sobre datos emparejados (x, y). Devuelve los coeficientes y R².';
      case 'exp_fit':
        return 'Regresión exponencial por mínimos cuadrados y = a·e^(b·x) sobre datos emparejados (x, y) (ajuste por transformación log-lineal). Devuelve a, b y R².';
      case 'at_most':
        return 'Como máximo k de las condiciones `nombre=valor` dadas pueden cumplirse — las condiciones reificadas suman k o menos.';
      case 'exactly':
        return 'Exactamente k de las condiciones `nombre=valor` dadas se cumplen — las condiciones reificadas suman exactamente k.';
      case 'implies':
        return 'Implicación material sobre dos condiciones `nombre=valor`: si la primera se cumple, la segunda también debe cumplirse (a=1 ⇒ b=2).';
      case 'gcc':
        return 'Cardinalidad global: cada valor listado debe aparecer un número exacto de veces entre las variables (valor 1 dos veces, valor 2 una vez, …).';
      case 'among':
        return 'La variable declarada c es igual al número de variables listadas que toman un valor del conjunto dado.';
      case 'nvalue':
        return 'La variable declarada c es igual al número de valores DISTINTOS que toman las variables listadas. Minimiza c para usar los menos posibles.';
      case 'at_most_in_a_row':
        return 'Ninguna racha de más de `max` `valor`es consecutivos en la secuencia — compilado a un pequeño autómata finito (restricción regular).';
      case 'value_precedence':
        return 'Ruptura de simetría: el valor order[i+1] no puede aparecer antes que order[i]. Agrupa valores intercambiables (p. ej. colores de mapa) para enumerar un solo representante por clase.';
      case 'table':
        return 'La tupla (x, y, z) debe coincidir con una de las filas listadas. Codifica relaciones arbitrarias: matrices de compatibilidad, combinaciones permitidas, tablas de pistas de acertijos lógicos.';
      case 'element':
        return 'Acceso indexado: list[idx] == value, índice base 0. Modela indirección como «el coste de la opción elegida es v».';
      case 'diff_n':
        return 'Rectángulos 2D sin solapamiento: cada tupla coloca un rectángulo w×h en la esquina inferior izquierda (x, y). Modela empaquetado, teselado y planos de planta; la pestaña DSL dibuja la disposición hallada a escala.';
      case 'circuit':
        return 'Un único circuito hamiltoniano sobre variables sucesoras: next[i] es el nodo visitado tras el nodo i, y el circuito debe alcanzar cada nodo una vez y volver al inicio. Modela el viajante de comercio y el enrutamiento; la pestaña DSL dibuja el circuito como grafo dirigido. `subcircuit` permite nodos no visitados (bucles).';
      case 'soft':
        return 'Una preferencia MaxCSP: el solucionador la satisface cuando puede, aportando su peso (1 por defecto) a la puntuación. Cuando las preferencias entran en conflicto, gana la asignación que maximiza el peso total satisfecho. La pestaña DSL muestra una puntuación de satisfacción y qué preferencias se cumplieron.';
      case 'set_var':
        return 'Las variables de conjunto eligen un subconjunto de un universo entero — selección de equipo / comité. Declara con `set S from lo..hi`, luego moldea: `card(S) = k` (también `<=`, `in a..b`), `subset(A, B)`, `disjoint(A, B)`, `setEquals(A, B)`, `S contains e`, `S excludes e`. Las soluciones se muestran como grupos de fichas.';
      case 'dot':
        return 'Producto escalar de dos vectores de igual longitud: Σ aᵢ·bᵢ. Devuelve un escalar.';
      case 'cross':
        return 'Producto vectorial de dos vectores 3D: el vector ortogonal a ambos, de longitud |a||b|sin θ.';
      case 'norm':
        return 'Longitud euclídea (norma 2) de un vector: √(Σ vᵢ²).';
      case 'unit':
        return 'Vector unitario en la dirección de v: v / norm(v). Misma dirección, longitud 1.';
      case 'mod':
        return 'Módulo: el resto de a ÷ n. La tecla `mod` inserta el operador entre dos enteros.';
      case 'nth_root':
        return 'La raíz n-ésima de x, es decir x^(1/n). La tecla abre un pequeño diálogo para el grado n y el radicando x.';
      case 'sin':
        return 'Seno de x (x en radianes).';
      case 'cos':
        return 'Coseno de x (x en radianes).';
      case 'tan':
        return 'Tangente de x = sin(x)/cos(x) (x en radianes).';
      case 'asin':
        return 'Arcoseno: el ángulo cuyo seno es x.';
      case 'acos':
        return 'Arcocoseno: el ángulo cuyo coseno es x.';
      case 'atan':
        return 'Arcotangente: el ángulo cuya tangente es x.';
      case 'sinh':
        return 'Seno hiperbólico: (eˣ − e⁻ˣ)/2.';
      case 'cosh':
        return 'Coseno hiperbólico: (eˣ + e⁻ˣ)/2.';
      case 'tanh':
        return 'Tangente hiperbólica: sinh(x)/cosh(x).';
      case 'asinh':
        return 'Arcoseno hiperbólico (inversa de sinh).';
      case 'acosh':
        return 'Arcocoseno hiperbólico.';
      case 'atanh':
        return 'Arcotangente hiperbólica.';
      case 'ln':
        return 'Logaritmo natural (base e) de x.';
      case 'log':
        return 'Logaritmo decimal (base 10) de x.';
      case 'exp':
        return 'Función exponencial e^x.';
      case 'abs':
        return 'Valor absoluto de x — también el módulo de un número complejo.';
      case 'sqrt':
        return 'Raíz cuadrada de x (valor principal, rama no negativa).';
      case 'pi':
        return 'La constante π ≈ 3,14159 — circunferencia de un círculo dividida por su diámetro. La tecla inserta el símbolo.';
      case 'imaginary_unit':
        return 'La unidad imaginaria i, con i² = −1. Representada internamente como I de SymEngine.';
      case 'euler_gamma':
        return 'La constante de Euler-Mascheroni γ ≈ 0,57722 — el límite de (Σ 1/k − ln n) cuando n → ∞.';
      case 'infinity':
        return 'El infinito positivo ∞ — como cota en límites e integrales impropias, no como valor a calcular.';
      case 'sudoku_regular':
        return "Reglas clásicas del Sudoku: cada fila, columna y caja "
            "contiene cada dígito exactamente una vez. Hay plantillas para "
            "4×4, 6×6, 8×8, 9×9, 10×10, 12×12, 15×15 y 16×16.";
      case 'sudoku_x':
        return "Sudoku-X: reglas clásicas del Sudoku más las dos diagonales "
            "principales, que también son «todas distintas». Se ofrece como "
            "plantilla 8×8.";
      case 'sudoku_disjoint':
        return "Grupos disjuntos: reglas clásicas más una restricción «todas "
            "distintas» adicional sobre las celdas que ocupan la misma "
            "posición dentro de la caja, en todas las cajas.";
      case 'sudoku_killer':
        return "Sudoku killer: sin pistas dadas; en su lugar, la cuadrícula "
            "se divide en «jaulas», cada una «todas distintas» y con suma "
            "igual a un objetivo dado.";
      case 'eq_op':
        return 'Test de igualdad — devuelve true cuando ambos lados evalúan al mismo valor.';
      case 'ne_op':
        return 'Test de desigualdad — devuelve true cuando los dos lados difieren.';
      case 'lt_op':
        return 'Comparación estrictamente menor.';
      case 'le_op':
        return 'Comparación menor o igual.';
      case 'gt_op':
        return 'Comparación estrictamente mayor.';
      case 'ge_op':
        return 'Comparación mayor o igual.';
      case 'and_op':
        return 'Conjunción lógica — true solo cuando ambos operandos son true.';
      case 'or_op':
        return 'Disyunción lógica — true si al menos un operando es true.';
      case 'not_op':
        return 'Negación lógica — invierte true a false y viceversa.';
      case 'xor_op':
        return 'O exclusivo — true cuando exactamente un operando es true.';
      case 'if_cond':
        return 'Condicional — evalúa la condición, devuelve la rama then si es true, de lo contrario la rama else.';
      default:
        return null;
    }
  }

  @override
  String? functionRefExampleHint(String id, int index) {
    final list = _esHints[id];
    if (list == null || index < 0 || index >= list.length) return null;
    return list[index];
  }

  static const _esHints = <String, List<String>>{
    'solve': [
      "En CrispMath, `solve(x^2 - 1, x)` devuelve una lista de raíces al "
          "estilo de Python. La llamada subyacente es el `solve()` de "
          "SymEngine (la rama de raíces racionales para polinomios), envuelta "
          "por el puente y serializada de nuevo a una cadena de Dart.",
      "`=` en la entrada se acepta como sintaxis de ecuación: el "
          "preprocesador normaliza `lhs = rhs` a `lhs - rhs` antes de la "
          "llamada al puente.",
      "Las raíces complejas vuelven como el literal `I` de SymEngine. Si las "
          "reutilizas en otras llamadas (p. ej. `expand((-I)*(I))`), el "
          "puente las mantiene simbólicas.",
      "También se resuelven las DESIGUALDADES polinómicas: las raíces dividen la recta en intervalos y el signo de cada intervalo decide. También ≤/≥, extremos con radicales exactos y los casos ≠ / punto / ℝ / ∅.",
    ],
    'expand': [
      "En CrispMath, `expand((x + 1)^2)` devuelve el desarrollo del binomio. "
          "La llamada subyacente es el `expand()` de SymEngine, que descompone "
          "los nodos `Pow` y `Mul` y agrupa los términos semejantes.",
      "Los coeficientes coinciden con la fila 5 del triángulo de Pascal: "
          "1, 5, 10, 10, 5, 1, cada uno multiplicado por la potencia de 2 "
          "correspondiente.",
      "La identidad de la diferencia de cuadrados, útil en combinación con "
          "`factor` para alternar entre las formas.",
    ],
    'simplify': [
      "En CrispMath, `simplify` cancela el factor común `(x - 2)`. La "
          "llamada subyacente es el `simplify()` de SymEngine, que prueba "
          "`rational_simplify` más un pequeño conjunto de reglas de "
          "reescritura.",
      "Agrupación de términos semejantes en una entrada polinómica: "
          "internamente es simplemente `expand` seguido de la fusión de "
          "coeficientes.",
      "Identidad pitagórica; SymEngine aplica la regla de reescritura "
          "trigonométrica antes de devolver el literal `1`.",
    ],
    'factor': [
      "En CrispMath, `factor(x^2 - 1)` devuelve la factorización como "
          "diferencia de cuadrados. La llamada subyacente es el `factor()` de "
          "SymEngine, que usa Berlekamp / Cantor–Zassenhaus para polinomios "
          "de una variable sobre Q.",
      "Identidad de la suma/diferencia de cubos: un factor lineal por un "
          "trinomio de segundo grado irreducible sobre Q.",
      "La factorización se detiene en la irreducibilidad sobre Q: `x^2 + 1` "
          "no se descompone más sin admitir raíces complejas.",
    ],
    'diff': [
      "En CrispMath, `diff(...)` aplica término a término las reglas de la "
          "potencia y de la constante. La llamada subyacente es el `diff()` "
          "de SymEngine, que recorre el árbol de la expresión y emite un "
          "nuevo nodo `Add` simbólico.",
      "Regla de la cadena: SymEngine aplica `diff(sin(u))/du * du/dx` para el "
          "interior `u = x^2`.",
      "Regla del producto: observa que SymEngine deja el resultado sin "
          "factorizar. Pasado por `factor`, se saca `exp(x)` como factor "
          "común.",
    ],
    'integrate': [
      "En CrispMath, la integral indefinida `integrate(...)` se delega en el "
          "`integrate()` de SymEngine. La integración por partes se aplica "
          "automáticamente cuando un factor se deriva a un polinomio.",
      "Forma definida: cuando SymEngine dispone de una primitiva en forma "
          "cerrada, aplica el teorema fundamental del cálculo. Si falla "
          "simbólicamente, CrispMath recurre a la regla de Simpson "
          "(200 subintervalos).",
      "Fracciones parciales: 1/(x²-1) = 1/(2(x-1)) - 1/(2(x+1)). SymEngine "
          "realiza el cálculo automáticamente.",
    ],
    'subst': [
      "En CrispMath, `subst` reescribe el árbol de la expresión y luego "
          "intenta una pasada de simplificación. La llamada subyacente es el "
          "`xreplace()` de SymEngine (sustitución solo de variables, sin "
          "coincidencia de patrones).",
      "Las constantes numéricas `pi`, `e` y la unidad imaginaria `I` las "
          "reconoce SymEngine y se propagan a través de la identidad "
          "trigonométrica.",
      "La sustitución es simbólica: las variables libres no relacionadas `a` "
          "y `b` permanecen intactas.",
    ],
    'limit': [
      "En CrispMath, `limit(...)` es un método numérico: el puente evalúa la "
          "expresión en una sucesión de puntos que convergen a `point` y "
          "comunica el límite cuando muestras consecutivas concuerdan a la "
          "precisión de trabajo. Sin desarrollo en serie simbólico.",
      "El literal `oo` es el centinela de infinito de SymEngine: el "
          "preprocesador lo reconoce antes del envío. Usa `-oo` para el "
          "infinito negativo.",
      "Tiende al número de Euler. Como la vía es numérica, el resultado es "
          "un número en coma flotante; usa `e(N)` para la constante en alta "
          "precisión.",
    ],
    'gcd': [
      "En CrispMath, el `gcd(...)` entero usa la recurrencia de Euclides "
          "gcd(a, b) = gcd(b, a mod b). La llamada subyacente es el `gcd()` "
          "de SymEngine, que en el caso entero recurre a `mpz_gcd` de GMP.",
      "MCD de polinomios mediante el algoritmo de subresultantes (PRS). Útil "
          "como paso previo a `simplify` para las cancelaciones.",
      "Convención: `gcd(0, n) = |n|`. Coincide con la definición matemática "
          "que trata el 0 como múltiplo de todo entero.",
    ],
    'lcm': [
      "En CrispMath, el `lcm(...)` entero se calcula mediante la identidad "
          "`lcm(a, b) = |a*b| / gcd(a, b)`. La llamada subyacente es el "
          "`lcm()` de SymEngine, que delega en `mpz_lcm` de GMP.",
      "36 = 2²·3², la unión de los factores en potencias de primos de "
          "12 = 2²·3 y 18 = 2·3².",
      "El mcm de polinomios elige el múltiplo de mayor grado: `x^2 - 1` ya "
          "contiene `x + 1` como factor.",
    ],
    'polygcd': [
      "En CrispMath, `polygcd` ejecuta el algoritmo de Euclides con "
          "coeficientes racionales exactos (Dart puro). Ambos polinomios "
          "comparten el factor `x - 1`; el resultado se normaliza a mónico.",
      "Polinomios coprimos dan la constante mónica 1.",
    ],
    'polydiv': [
      "División exacta — el resto es cero. "
          "`x² - 1 = (x + 1)(x - 1)`.",
      "No exacta: `x² + 3x + 5 = (x + 2)(x + 1) + 3`.",
    ],
    'polyresultant': [
      "Se calcula como el determinante de la matriz de Sylvester. Se anula "
          "aquí porque ambos se anulan en `x = 1`.",
      "Un resultante no nulo certifica que los dos polinomios son coprimos "
          "sobre ℚ.",
    ],
    'polydiscriminant': [
      "Para `x² + bx + c` el discriminante es `b² − 4c`: aquí 25 − 24 = 1. "
          "CrispMath usa `(−1)^(n(n−1)/2)·Res(p, p′)/aₙ`.",
      "`(x − 2)²` tiene una raíz doble, así que el discriminante es 0.",
    ],
    'polyfactor': [
      "En CrispMath, `polyfactor` reduce el polinomio módulo k, realiza una "
          "factorización libre de cuadrados y luego el algoritmo de "
          "Berlekamp (Dart puro). Los coeficientes se muestran como restos "
          "en [0, k), así que `x − 1` aparece como `x + 4` módulo 5.",
      "`x⁴ + 1` es irreducible sobre ℚ pero es una cuarta potencia perfecta "
          "módulo 2 — la factorización libre de cuadrados recupera la "
          "multiplicidad.",
      "Irreducible sobre 𝔽₂ — un polinomio primitivo para construir GF(8). "
          "Un único factor se devuelve sin cambios.",
    ],
    'gamma': [
      "Para un entero positivo n, Γ(n) = (n − 1)!, así que Γ(5) = 4! = 24. "
          "Evaluada numéricamente mediante `basic_evalf` de SymEngine (MPFR).",
      "Γ(½) = √π — la constante tras la integral de Gauss. Graficable: "
          "dibuja `gamma(x)` para ver los polos en los enteros no positivos.",
    ],
    'zeta': [
      "El problema de Basilea: ζ(2) = π²/6 ≈ 1,6449. Evaluada numéricamente "
          "mediante MPFR.",
      "ζ(4) = π⁴/90. Los valores en enteros pares son todos múltiplos "
          "racionales de potencias de π.",
    ],
    'erf': [
      "erf es impar, con erf(0) = 0 y erf(x) → 1 cuando x → ∞. Graficable: "
          "dibuja `erf(x)` para la sigmoide clásica.",
      "La función error complementaria erfc(x) = 1 − erf(x).",
    ],
    'lambertw': [
      "La constante omega Ω, solución de Ω·e^Ω = 1. Resuelve ecuaciones de "
          "la forma x·eˣ = c.",
      "W(0) = 0, pues 0·e⁰ = 0.",
    ],
    'beta': [
      "B(2, 3) = 1!·2!/4! = 2/24 = 1/12. Sustenta la distribución Beta en "
          "estadística.",
      "B(1, 1) = Γ(1)²/Γ(2) = 1 — una distribución Beta uniforme.",
    ],
    'besselj': [
      "J₀ en x = 1. Las Jₙ resuelven x²y″ + xy′ + (x² − n²)y = 0 — "
          "membranas vibrantes, guías de ondas. Mediante `mpfr_jn` de MPFR. "
          "Graficable: dibuja `besselj(0, x)`.",
      "Jₙ(0) = 0 para n ≥ 1, mientras que J₀(0) = 1.",
    ],
    'bessely': [
      "La segunda solución independiente de la ecuación de Bessel; "
          "Yₙ(x) → −∞ cuando x → 0⁺. Mediante `mpfr_yn` de MPFR.",
      "Graficable: dibuja `bessely(0, x)` junto a `besselj(0, x)`.",
    ],
    'factorial': [
      "En CrispMath, el sufijo `n!` y `factorial(n)` son equivalentes: el "
          "preprocesador reescribe el sufijo como llamada. Para `n ≤ 1000` "
          "calculamos en Dart con multiplicación `BigInt`; más allá, la "
          "llamada subyacente es el `factorial()` de SymEngine.",
      "158 dígitos, conservados exactamente gracias a la vía BigInt: pasar a "
          "IEEE-754 redondearía aquí a 1,0 × 10^157.",
      "Convención del producto vacío: 0! = 1. Necesaria para que la "
          "recurrencia n! = n · (n-1)! termine en 1.",
    ],
    'extrema': [
      'También con palabras: `mínimo de x^2 - 4x`, `vértice de x^2 - 4x`.',
    ],
    'inflection': [
      'También con palabras: `puntos de inflexión de x^3 - 3x^2`.',
    ],
    'domain': [
      'También con palabras: `dominio de 1/(x^2 - 4)`.',
    ],
    'tangent': [
      'También con palabras: `tangente a x^2 en 3`.',
    ],
    'valuerange': [
      'También con palabras: `recorrido de x^2 - 4x`.',
    ],
    'asymptotes': [
      'También con palabras: `asíntotas de 1/(x - 2)`.',
    ],
    'period': [
      'También con palabras: `período de sin(2x)`.',
    ],
    'symmetry': [
      'También con palabras: `simetría de x^3 - x`.',
    ],
    'areabetween': [
      'También con palabras: `área entre x^2 y x`.',
    ],
    'arclength': [
      'También con palabras: `longitud de arco de x^2 de 0 a 1`.',
    ],
    'implicitdiff': [
      'También con palabras: `derivada implícita de x^2 + y^2 = 25`.',
    ],
    'gradient': [
      'También con palabras: `gradiente de x^2 + y^2`.',
    ],
    'solvewithin': [
      'También con palabras: `sin(x) = 1/2 entre 0 y 2pi`, `x^2 = 4, x > 0`.',
    ],
    'apart': [
      'También con palabras: `fracciones parciales de 1/(x^2 - 1)`.',
      'Primero va el cociente; el resto se descompone.',
    ],
    'dsolve': [
      "Ecuación característica r^2 + 3r + 2 = 0 con raíces -1 y -2; cada "
          "raíz aporta un modo exponencial. Los pares complejos dan "
          "exp*(cos + sin); las raíces dobles, (C1 + C2*x)*exp.",
      "Solución homogénea más una particular polinómica por coeficientes "
          "indeterminados — todo en aritmética racional exacta, sin "
          "deriva de coma flotante en los coeficientes.",
      "`dsolve` se puede omitir, dy/dx es y', y los valores iniciales fijan las constantes. También valen otras letras: `dv/dt = -k*v`.",
    ],
    'taylor': [
      "Solo potencias impares: el seno es una función impar. El desarrollo "
          "se corta antes de x^8 (resto O(x^8)); los coeficientes son "
          "(-1)^k/(2k+1)!.",
      "`series(f, x, n)` es el atajo del desarrollo de Maclaurin (punto 0). "
          "Los coeficientes de la serie exponencial son 1/k!.",
    ],
    'linsolve': [
      "Cada ecuación puede escribirse como \"lado izquierdo = lado "
          "derecho\" o como expresión (implícitamente = 0). Se resuelve de "
          "forma exacta con linsolve() de SymEngine.",
      "Los resultados quedan como fracciones exactas, sin redondeo de coma "
          "flotante. Los sistemas con infinitas soluciones devuelven "
          "un error.",
    ],
    'fibonacci': [
      "En CrispMath, `fib(n)` y `fibonacci(n)` son la misma llamada. Para "
          "`n ≤ 90` usamos una tabla precalculada; para `n` mayores, la "
          "llamada subyacente es el `fibonacci()` de SymEngine, que usa "
          "duplicación rápida (O(log n) multiplicaciones mediante GMP).",
      "El 50.º número de Fibonacci: muy por encima del límite de la tabla "
          "para términos pequeños, pero aún cabe en un entero con signo de "
          "64 bits.",
      "Pasa a la vía respaldada por GMP. La duplicación rápida evita la "
          "recurrencia lineal O(n), de modo que incluso fib(10000) queda por "
          "debajo de un segundo.",
    ],
    'isprime': [
      "En CrispMath, `isprime(n)` devuelve una etiqueta booleana. La llamada "
          "subyacente es `mpz_probab_prime_p` de GMP (25 rondas de "
          "Miller-Rabin, cota de error 4^-25 ≈ 9×10^-16) mediante el módulo "
          "`ntheory` de SymEngine. 2027 es el 308.º número primo.",
      "2024 = 2³·11·23.",
      "El noveno número primo de Mersenne, M61. Miller-Rabin se resuelve aún "
          "en microsegundos a este tamaño: el coste está en las "
          "exponenciaciones modulares, no en la longitud en bits.",
    ],
    'nextprime': [
      "En CrispMath, `nextprime(n)` itera desde `n+1` y prueba cada "
          "candidato. La llamada subyacente es el `ntheory::nextprime()` de "
          "SymEngine, que usa la criba de FLINT sobre ventanas cortas cuando "
          "el hueco es grande.",
      "Estrictamente mayor: `nextprime(p)` nunca es `p` mismo, aunque `p` sea "
          "primo.",
    ],
    'prevprime': [
      "En CrispMath, `prevprime(n)` desciende desde `n-1`. La llamada "
          "subyacente es el `ntheory::prevprime()` de SymEngine.",
      "Por debajo de 2 no existen primos; el puente lanza un error en lugar "
          "de devolver un valor centinela. CrispMath muestra la etiqueta de "
          "error.",
    ],
    'factorint': [
      "En CrispMath, `factorint(n)` devuelve una descomposición en primos "
          "ya formateada. La llamada subyacente es `fmpz_factor` de FLINT, "
          "con la envoltura ntheory de SymEngine por delante; CrispMath "
          "convierte la lista de (primo, exponente) en la representación con "
          "dígitos Unicode en superíndice.",
      "El 8.º número primo de Mersenne, M31. Un único factor (él mismo): "
          "`factorint` se cortocircuita cuando la entrada es prima.",
      "Caso límite: por convención, 1 tiene la factorización vacía; "
          "CrispMath lo muestra como el literal `1` en vez de una cadena "
          "vacía.",
    ],
    'divisors': [
      "En CrispMath, `divisors(n)` se deriva en Dart puro a partir de "
          "`factorint(n)`: cada producto de potencias de primos pᵏ con "
          "0 ≤ k ≤ exponente. La cantidad es ∏(eᵢ + 1) — aquí (2+1)(1+1) = 6.",
      "28 es un número perfecto: la suma de sus divisores propios (todos "
          "salvo el propio 28) es 28.",
    ],
    'totient': [
      "Los cuatro restos coprimos con 12 son {1, 5, 7, 11}. CrispMath calcula "
          "φ a partir de la factorización en primos mediante `fmpz_euler_phi` "
          "de FLINT.",
      "Para un primo p, φ(p) = p − 1, ya que todo entero positivo menor es "
          "coprimo con p.",
    ],
    'modpow': [
      "Exponenciación rápida (cuadrar y multiplicar) mediante `mpz_powm` de "
          "GMP — la operación básica de la aritmética modular y (en su "
          "versión escolar) de RSA / Diffie-Hellman. El gigantesco `2¹⁰⁰` "
          "nunca se forma de manera explícita.",
      "Un exponente negativo invierte primero la base, así que "
          "`modpow(a, -1, m)` equivale a `modinv(a, m)` — aquí 3⁻¹ ≡ 4 "
          "(mod 11). Error si mcd(a, m) ≠ 1.",
    ],
    'modinv': [
      "El único x en [0, m) con a·x ≡ 1 (mod m), mediante `mpz_invert` de "
          "GMP. Comprobación: 3·4 = 12 ≡ 1 (mod 11).",
      "Solo las unidades módulo m son invertibles. mcd(2, 4) = 2 ≠ 1, así que "
          "no existe inverso.",
    ],
    'jacobi': [
      "Para un primo n, el símbolo de Jacobi coincide con el símbolo de "
          "Legendre — aquí 2 es un residuo cuadrático módulo 7 (pues 3² ≡ 2). "
          "Mediante `mpz_jacobi` de GMP.",
      "El símbolo es 0 exactamente cuando mcd(a, n) ≠ 1; aquí mcd(6, 9) = 3.",
    ],
    'cfrac': [
      "En CrispMath, `cfrac` realiza un desarrollo exacto en BigInt sobre una "
          "aproximación MPFR de alta precisión de la constante. El término "
          "grande 292 es justamente por qué el convergente 355/113 aproxima "
          "π de forma tan notable.",
      "Para un racional exacto el desarrollo es finito — no es más que el "
          "algoritmo de Euclides registrando sus cocientes.",
    ],
    'convergent': [
      "Milü — la aproximación de π de Zu Chongzhi (siglo V), exacta hasta "
          "seis decimales. CrispMath pliega los primeros k+1 cocientes "
          "parciales de `cfrac` en la fracción.",
      "La aproximación escolar de π; `convergent(x, 0)` es la parte entera "
          "⌊x⌋.",
    ],
    'pi_precision': [
      "En CrispMath, `pi(N)` es una llamada con tratamiento especial, "
          "dirigida a la vía de alta precisión antes de que SymEngine la vea. "
          "La llamada subyacente es `mpfr_const_pi` de MPFR con precisión "
          "⌈N·log2(10)⌉ + 16 bits de guarda, seguida de la conversión a "
          "base 10.",
      "Con N = 100 la precisión de trabajo es de unos 348 bits. Los bits de "
          "guarda impiden que la conversión de base muestre dígitos finales "
          "redondeados.",
    ],
    'e_precision': [
      "En CrispMath, `e(N)` refleja la canalización de `pi(N)`: "
          "`mpfr_const_e` de MPFR (que usa la serie de Taylor Σ 1/k!) con "
          "precisión ⌈N·log2(10)⌉ + 16 bits de guarda, y luego la "
          "representación en base 10.",
      "Lo bastante corto para memorizarlo: útil como comprobación rápida de "
          "precisión frente a `limit((1 + 1/n)^n, n, oo)`.",
    ],
    'sqrt_precision': [
      "En CrispMath, el `sqrt(k, N)` de dos argumentos es la vía de alta "
          "precisión. La llamada subyacente es `mpfr_sqrt_ui` de MPFR con "
          "precisión ⌈N·log2(10)⌉ + 16 bits de guarda. El `sqrt(2)` de un "
          "argumento devuelve en cambio el `sqrt(2)` simbólico mediante "
          "SymEngine.",
      "Útil para verificar: `sqrt(3, N)` debería concordar con dígitos de "
          "referencia obtenidos de forma independiente.",
    ],
    'eulergamma_precision': [
      "En CrispMath, `EulerGamma(N)` usa `mpfr_const_euler` de MPFR, que "
          "evalúa γ mediante la fórmula de Brent–McMillan (funciones de "
          "Bessel modificadas). La precisión es ⌈N·log2(10)⌉ + 16 bits de "
          "guarda, igual que la canalización de `pi(N)` y `e(N)`.",
      "γ no tiene forma cerrada conocida. La rutina de MPFR es la "
          "implementación de referencia estándar; CrispMath se limita a "
          "mostrar la cadena de dígitos.",
    ],
    'evalf': [
      "En CrispMath, `evalf` analiza cualquier expresión y la dirige a "
          "`basic_evalf` de SymEngine con ⌈N·log2(10)⌉ + 8 bits. El "
          "equivalente genérico de `pi(N)` / `e(N)`: funciona con "
          "logaritmos, raíces, sumas y las funciones especiales.",
      "Combínalo con funciones especiales para valores de alta precisión: "
          "ζ(2) = π²/6. Los resultados no reales se rechazan (el complejo "
          "de alta precisión es una vía aparte).",
    ],
    'cevalf': [
      "En CrispMath, `cevalf` usa `basic_evalf` de SymEngine en la vía MPC "
          "(compleja). (1+i)¹⁰ = 32i. La unidad imaginaria es el literal `I`.",
      "Donde `evalf` rechaza un resultado no real, `cevalf` devuelve el "
          "valor complejo completo: √(−2) = i·√2.",
    ],
    'matrix_literal': [
      "En CrispMath, el literal `Matrix(...)` lo reconoce el evaluador de "
          "matrices antes de que el motor vea la expresión. La llamada "
          "subyacente es el constructor `DenseMatrix` de SymEngine: la "
          "disposición de filas/columnas se fija en la construcción.",
      "Las celdas siguen siendo simbólicas: los racionales no se reducen a "
          "coma flotante. Lo mismo ocurre con los símbolos libres: "
          "`Matrix([[a, b], [c, d]])` se acepta y se propaga por `det` / "
          "`inv` / `rref`.",
      "Las matrices no cuadradas valen para `transpose` y `rref` pero fallan "
          "en `det` / `inv`, que exigen una entrada cuadrada.",
    ],
    'det': [
      "En CrispMath, `det(M)` se evalúa como un único escalar. La llamada "
          "subyacente es el `DenseMatrix::det()` de SymEngine, que usa el "
          "algoritmo sin fracciones de Bareiss: exacto para entradas "
          "simbólicas/racionales, sin desbordamiento en coma flotante.",
      "Ejemplo clásico de libro de texto 3×3: el desarrollo por cofactores "
          "de Laplace da el mismo resultado en 6 términos.",
      "Las entradas simbólicas pasan sin cambios. Bareiss mantiene el "
          "resultado como un `Add` de SymEngine en lugar de un número en coma "
          "flotante.",
    ],
    'inv': [
      "En CrispMath, `inv(M)` devuelve `adj(M)/det(M)`. La llamada subyacente "
          "es el `DenseMatrix::inv()` de SymEngine, que usa la eliminación de "
          "Gauss-Jordan sobre los racionales: las entradas vuelven como "
          "fracciones exactas, no como coma flotante.",
      "La matriz identidad es su propia inversa: una comprobación rápida de "
          "que el puente hace el viaje de ida y vuelta correctamente.",
      "Una entrada singular (det = 0) da un error limpio en lugar de "
          "devolver números enormes sin sentido. La etiqueta de error aparece "
          "en el historial de la calculadora.",
    ],
    'transpose': [
      "En CrispMath, `transpose(M)` está implementado del lado de Dart "
          "porque el puente no expone un punto de entrada de transposición. "
          "Reservamos una nueva `SymEngineMatrix` con dimensiones "
          "intercambiadas y copiamos las celdas una a una.",
      "Entrada rectangular: una 2×3 pasa a ser una 3×2, útil para "
          "disposiciones de datos pareados.",
      "Idempotente tras dos aplicaciones. Verifica que el intercambio de "
          "celdas deja intacto el contenido simbólico.",
    ],
    'rref': [
      "En CrispMath, `rref` ejecuta Gauss-Jordan en Dart y llama al "
          "`simplify()` de SymEngine en cada actualización de celda. El "
          "puente no expone `rref` directamente, así que el algoritmo recorre "
          "las columnas de izquierda a derecha, escala la fila pivote y luego "
          "elimina la columna por encima y por debajo.",
      "Entrada de rango deficiente: la segunda fila se reduce a todo ceros. "
          "Útil para detectar visualmente la dependencia lineal.",
      "El escalado del pivote normaliza a 1 las entradas principales. La "
          "detección simbólica de valores no nulos es el punto débil: véase "
          "la nota del algoritmo en `matrix_evaluator.dart`.",
    ],
    'matrix_arithmetic': [
      "En CrispMath, las operaciones binarias con matrices las gestiona el "
          "evaluador de matrices cuando ambos operandos se analizan como "
          "literales `Matrix(...)`. La llamada subyacente es `add_dense_dense` "
          "de SymEngine; la resta pasa por `add_dense_dense` con una negación "
          "elemento a elemento del lado derecho.",
      "La multiplicación es el producto escalar fila por columna habitual "
          "mediante `mul_dense_dense` de SymEngine. La multiplicación por la "
          "derecha por la identidad es una comprobación de funcionamiento.",
      "La resta es elemento a elemento; una discrepancia de dimensiones falla "
          "limpiamente con `Error: matrix - failed: …`.",
    ],
    'eigenvalues': [
      "Matriz 2×2 simétrica — solución en forma cerrada por el polinomio "
          "característico. Los valores propios siempre son reales para "
          "matrices simétricas.",
      "La matriz identidad tiene todos los valores propios iguales a 1.",
      "Matriz de rotación — los valores propios son pares conjugados "
          "complejos ±i. El algoritmo QR maneja bloques 2×2 de Schur reales.",
    ],
    'eigenvectors': [
      "El espacio nulo de (A − λI). Todo múltiplo es también un vector propio.",
    ],
    'mean': [
      "En CrispMath, `mean` la calcula `DescriptiveStats.mean` (véase "
          "`lib/engine/statistics.dart`): una suma en una pasada / n. Para "
          "datos pareados o agrupados, el módulo de Estadística también ofrece "
          "desviación típica, mediana, cuartiles y el rango intercuartílico.",
      "Entrada en coma flotante: la implementación acumula en `double`, así "
          "que listas muy grandes o de magnitudes mezcladas pueden requerir "
          "un algoritmo de suma estable si necesitas más de 15 dígitos.",
    ],
    'one_sample_t': [
      "En CrispMath, `oneSampleT` está en "
          "`lib/engine/hypothesis_tests.dart`. La llamada subyacente calcula "
          "t = (x̄ − μ₀) / (s / √n) y lee el valor p bilateral de "
          "`TDistribution.cdf` con df = n − 1.",
      "La muestra está claramente por encima de μ₀ = 70, así que la prueba "
          "rechaza H₀ (media = 70) con α = 0,05. Compárese con `paired_t`, una "
          "prueba t para una muestra sobre el vector de diferencias.",
    ],
    'welch_t': [
      "En CrispMath, `welchT` está en "
          "`lib/engine/hypothesis_tests.dart`. La llamada subyacente calcula "
          "el estadístico t = (x̄_A − x̄_B) / √(s_A²/n_A + s_B²/n_B), luego "
          "aproxima los grados de libertad mediante Welch-Satterthwaite y lee "
          "el valor p en `TDistribution.cdf`.",
      "Caso de muestra diminuta: los gl de Welch ≈ 4 aunque n_A + n_B = 6, "
          "porque la distribución t de dos muestras ajusta la incertidumbre "
          "de la estimación de la varianza.",
    ],
    'paired_t': [
      "En CrispMath, `pairedT` se reduce a una prueba t de una muestra sobre "
          "el vector de diferencias d = después − antes. La llamada subyacente "
          "es la misma vía `TDistribution.cdf` que usa `welchT`, pero con "
          "gl = n - 1 (sin ajuste de Welch, ya que solo hay una estimación de "
          "la varianza que hacer).",
      "Caso límite: desplazamientos idénticos producen varianza nula en las "
          "diferencias, que la implementación presenta como el valor límite "
          "p = 0 en lugar de un NaN.",
    ],
    'anova_1': [
      "En CrispMath, `anovaOneWay` descompone la suma de cuadrados total en "
          "la suma de cuadrados entre grupos y dentro de los grupos. La "
          "llamada subyacente es F = MC_entre / MC_dentro con gl1 = K - 1 y "
          "gl2 = N - K, y luego `FDistribution.sf` para el valor p de la cola "
          "superior.",
      "Dispersiones iguales y medias bien separadas producen una F alta. Se "
          "rechaza H₀ (todas las medias iguales) al nivel α = 0,05.",
    ],
    'chi2_goodness': [
      "En CrispMath, `chiSquareGof` evalúa Σ (O - E)² / E y lee el valor p "
          "de la cola superior en `ChiSquaredDistribution.sf` con gl = k - 1, "
          "donde k es el número de categorías. Se supone que los recuentos de "
          "celda son ≥ 5: la implementación no aplica la corrección de Yates "
          "automáticamente.",
      "Coincidencia perfecta → χ² = 0 → no se rechaza H₀ a ningún nivel α.",
    ],
    'chi2_independence': [
      "En CrispMath, `chiSquareIndependence` calcula los recuentos esperados "
          "a partir de los marginales de fila × columna (E_ij = fila_i · "
          "columna_j / total), luego Σ (O - E)² / E con "
          "gl = (filas - 1) · (columnas - 1). El valor p subyacente proviene "
          "de `ChiSquaredDistribution.sf`.",
      "Fuerte concentración fuera de la diagonal → valor p bajo. Para tablas "
          "2×2 dispersas, prefiere `fisher_exact`, que no depende de la "
          "aproximación chi-cuadrado para muestras grandes.",
    ],
    'fisher_exact': [
      "En CrispMath, `fisherExact` enumera todas las tablas 2×2 con los "
          "mismos marginales y suma las probabilidades hipergeométricas de "
          "las tablas al menos tan extremas como la observada. La llamada "
          "subyacente calcula términos log-binomiales para evitar el "
          "desbordamiento con totales grandes, y luego exponencia; el valor p "
          "bilateral sigue la convención de R (suma de probabilidades de cola "
          "≤ la observada).",
      "Tabla simétrica → ninguna evidencia de asociación.",
    ],
    'wilcoxon': [
      "En CrispMath, `wilcoxonRankSum` une ambas muestras, asigna rangos "
          "corregidos por rangos medios, suma los rangos del grupo A e "
          "informa del z de la aproximación normal. La llamada subyacente "
          "aplica una corrección por empates a la varianza y lee el valor p "
          "bilateral en la función de distribución normal.",
      "Caso de muestra diminuta: la aproximación normal está en el límite con "
          "n_A + n_B = 6. Para muestras muy pequeñas conviene la distribución "
          "de permutación exacta (aún no incluida).",
    ],
    'sign_test': [
      "En CrispMath, `pairedSign` descarta los pares con diferencia nula, "
          "cuenta los positivos entre los n restantes y contrasta frente a "
          "una Binomial(n, 0,5). El valor p subyacente usa la cola binomial "
          "exacta: sin aproximación normal, por lo que es la opción adecuada "
          "para muestras pareadas muy pequeñas.",
      "Un par empatado (4 → 4) se descarta, dejando n = 3 positivos de 3 "
          "pares informativos. El valor p exacto bilateral es "
          "2 · min(Binom(3, 0,5).cdf(3), …).",
    ],
    'linreg': [
      "En CrispMath, la pestaña «Regresión» ajusta los datos mediante los "
          "estimadores de mínimos cuadrados en forma cerrada a = Sxy / Sxx y "
          "b = ȳ − a·x̄ (véase `lib/engine/statistics.dart`). La misma pestaña "
          "ofrece también modelos polinómico y exponencial.",
      "Puntos próximos a y = 2x dan una pendiente ≈ 2 y un R² cercano a 1: un "
          "ajuste lineal casi perfecto.",
    ],
    'poly_fit': [
      'El selector de grado (2–5) de la pestaña Regresión fija d; un grado mayor ajusta más curvatura pero arriesga sobreajuste. Basado en Statistics.polynomialFit.',
    ],
    'exp_fit': [
      'Regresa internamente ln(y) contra x, así que todos los y deben ser positivos; ajusta datos de crecimiento / decaimiento. Basado en Statistics.expFit.',
    ],
    'normal_dist': [
      "En CrispMath, la pestaña «Distribuciones» evalúa la función de "
          "distribución de la normal mediante la función de error "
          "(`Normal.cdf` en `lib/engine/statistics.dart`); x = μ + 2σ se sitúa "
          "en torno al percentil 97,7.",
      "El cuantil 0,95 es la función de distribución inversa: el valor por "
          "debajo del cual queda el 95 % de la masa (≈ μ + 1,645σ). Va de la "
          "mano de `erf`, que sustenta la función de distribución.",
    ],
    'binomial_dist': [
      "En CrispMath, la pestaña «Distribuciones» evalúa la función de masa "
          "binomial C(n, k)·pᵏ·(1−p)^(n−k) (`Binomial.pmf` en "
          "`lib/engine/statistics.dart`); con una tasa de defectos del 10 % "
          "sobre 20 artículos, el número de defectos más probable es la media, "
          "2.",
      "La función de distribución suma la función de masa de 0 a k. Aquí "
          "≈ 68 % de los lotes presentan a lo sumo dos defectos. La varianza "
          "es n·p·(1−p) = 1,8, así que la desviación típica ≈ 1,34.",
    ],
    'vars': [
      "En CrispMath, la línea `vars:` la analiza `DslToFlatZinc` (véase "
          "`lib/engine/csp_solver.dart`) y emite una declaración FlatZinc "
          "`var int: x :: …` por nombre. Las cotas del dominio son enteros "
          "concretos; los dominios simbólicos no se admiten.",
      "Un dominio `0..1` modela una variable booleana. FlatZinc tiene un tipo "
          "`var bool` aparte: el analizador no lo detecta, pero el solucionador "
          "trata el entero 0/1 con la misma eficiencia.",
    ],
    'all_different': [
      "En CrispMath, `allDifferent` se traduce a "
          "`all_different_int([a, b, c])` de FlatZinc. El solucionador "
          "subyacente (dart_csp) implementa la propagación por consistencia de "
          "cotas mediante el algoritmo de emparejamiento de Régin: mucho más "
          "rápido que el modo dos a dos en listas de argumentos grandes.",
      "Las plantillas de Sudoku del módulo Sudoku se construyen sobre pilas "
          "de restricciones `allDifferent`: una por fila, columna, caja y las "
          "zonas de variante que haya.",
    ],
    'no_overlap': [
      "En CrispMath, `noOverlap` se traduce a "
          "`disjunctive([s1, s2, s3], [4, 3, 2])` de FlatZinc. El "
          "solucionador subyacente usa edge-finding más el propagador θ-tree "
          "de Vilím: el mismo algoritmo que el integrado en MiniZinc.",
      "Problema clásico de secuenciación en una máquina. Combínalo con "
          "`minimize` sobre la expresión del makespan para obtener la "
          "planificación óptima. Véase el ejemplo resuelto para el programa "
          "DSL completo.",
    ],
    'cumulative': [
      "En CrispMath, `cumulative` se traduce a "
          "`cumulative([starts], [durations], [resources], capacity)` de "
          "FlatZinc. El solucionador subyacente usa propagación por "
          "calendario más razonamiento energético: variantes conscientes de "
          "la capacidad de los propagadores de `noOverlap`.",
      "El problema de planificación de proyectos con recursos limitados "
          "(RCPSP) apila varias restricciones `cumulative`, una por tipo de "
          "recurso. Véase el ejemplo resuelto `dslRcpsp` para un proyecto con "
          "dos recursos.",
    ],
    'minimize': [
      "En CrispMath, `minimize` emite `solve minimize __obj__;` de FlatZinc "
          "tras construir la variable objetivo mediante el análisis de la "
          "expresión lineal. El solucionador subyacente usa ramificación y "
          "acotación: comprobación de factibilidad y luego ajuste de la cota "
          "superior en cada solución que mejora.",
      "Véase el ejemplo resuelto `dslCoinChange`: minimiza sobre una suma de "
          "variables indicadoras para hallar el menor conjunto de monedas que "
          "suma el objetivo.",
    ],
    'maximize': [
      "En CrispMath, `maximize` emite `solve maximize __obj__;` de FlatZinc. "
          "El solucionador subyacente hace ramificación y acotación igual que "
          "`minimize`, pero con el ajuste de la cota inferior invertido.",
      "Problema clásico de la mochila 0/1. El DSL lo gestiona de forma "
          "natural como una declaración `vars: x_1, ... in 0..1` más una "
          "restricción de capacidad lineal y un objetivo lineal.",
    ],
    'at_least': [
      'Las condiciones pueden apuntar a cualquier valor, no solo booleanos — `atLeast(1, a=3, b=5)` significa a es 3 o b es 5 (o ambos).',
    ],
    'at_most': [
      'Combina con `atLeast` sobre las mismas condiciones para un número exacto, o usa `exactly` directamente.',
    ],
    'exactly': [
      'El caballo de batalla de los acertijos de lógica — «exactamente una persona tiene el gato», «exactamente dos casas son azules», etc.',
    ],
    'implies': [
      'Cadenas de `implies` codifican la lógica de pistas de los acertijos de Einstein / la cebra. Ver el ejemplo `logicGrid`.',
    ],
    'gcc': [
      'Básico en horarios y turnos — fija cuántas veces aparece cada turno/valor. Ver el ejemplo `nurseRostering`.',
    ],
    'among': [
      'Restringe o minimiza c para controlar cuántas variables caen en una categoría.',
    ],
    'nvalue': [
      'Con restricciones `!=` de adyacencia de grafo, minimizar nvalue da el número cromático. Ver el ejemplo `chromaticNumber`.',
    ],
    'at_most_in_a_row': [
      'Codifica reglas de fatiga / patrón que el mero conteo no puede expresar. El autómata tiene un estado por longitud de racha 0..max.',
    ],
    'value_precedence': [
      'Añádela a cualquier problema con valores intercambiables para eliminar los k! duplicados de reetiquetado del conjunto de soluciones.',
    ],
    'table': [
      'Cualquier relación sin fórmula limpia cabe en una tabla. Ver el ejemplo `menuPairing`.',
    ],
    'element': [
      'Combina con `minimize`/`maximize` sobre el valor consultado para optimizar una elección entre costes tabulados.',
    ],
    'diff_n': [
      'Las variables de coordenadas deben declararse; el ancho y el alto son literales enteros. El tamaño del contenedor se infiere de los rangos de las coordenadas.',
    ],
    'circuit': [
      'Cada variable sucesora debe declararse con un dominio que cubra 0..n-1. Añade `; labels=…` para nombrar los nodos en el grafo; usa `subcircuit` si algunos nodos pueden omitirse.',
    ],
    'soft': [
      'El cuerpo es una comparación simple (`x = 5`, `x < 3`, `x = y`). No puede combinarse con `minimize`/`maximize`: ambos son objetivos.',
    ],
    'set_var': [
      'Los elementos del universo son enteros. No puede combinarse con `minimize`/`maximize` ni `soft(…)`. Los miembros se muestran como fichas.',
    ],
    'dot': [
      'El producto escalar es |a||b|cos θ — cero exactamente cuando los vectores son ortogonales.',
    ],
    'cross': [
      'Regla de la mano derecha: x × y = z. Definido solo para vectores 3D.',
    ],
    'norm': [
      'El triángulo 3-4-5. `norm` es la magnitud por la que `unit` divide.',
    ],
    'unit': [
      'Normalizar conserva la dirección, descarta la magnitud — indefinido para el vector cero.',
    ],
    'mod': [
      'Se combina con `modpow` / `modinv` para aritmética modular; `a mod n` es `a − n·⌊a/n⌋`.',
    ],
    'nth_root': [
      'La raíz cúbica de 27. Para n = 2 usa la tecla √ dedicada; `ⁿ√x` cubre cualquier grado.',
    ],
    'sin': [
      'Período 2π, rango [-1, 1]. La calculadora interpreta el argumento en radianes.',
    ],
    'cos': [
      'Período 2π, rango [-1, 1]; cos es sin desplazado π/2.',
    ],
    'tan': [
      'Período π; indefinida donde cos(x)=0 (x = π/2 + kπ).',
    ],
    'asin': [
      'Dominio [-1, 1], rango principal [-π/2, π/2].',
    ],
    'acos': [
      'Dominio [-1, 1], rango principal [0, π].',
    ],
    'atan': [
      'Dominio todos los reales, rango principal (-π/2, π/2).',
    ],
    'sinh': [
      'Función impar, no acotada; la familia de las catenarias.',
    ],
    'cosh': [
      'Función par, mínimo 1 en x=0; forma de una cadena colgante.',
    ],
    'tanh': [
      'Impar, rango (-1, 1); función de activación común en redes neuronales.',
    ],
    'asinh': [
      'Dominio todos los reales; asinh(x) = ln(x + √(x²+1)).',
    ],
    'acosh': [
      'Dominio x ≥ 1; acosh(x) = ln(x + √(x²−1)).',
    ],
    'atanh': [
      'Dominio (-1, 1); atanh(x) = ½·ln((1+x)/(1−x)).',
    ],
    'ln': [
      'Inversa de exp; dominio x > 0. ln(e) = 1.',
    ],
    'log': [
      'Dominio x > 0. Para otras bases: ln(x)/ln(b).',
    ],
    'exp': [
      'Inversa de ln; siempre positiva, su propia derivada.',
    ],
    'abs': [
      'abs(x) = √(x²); para a+bi devuelve √(a²+b²).',
    ],
    'sqrt': [
      'sqrt(x) = x^(1/2). Para otros grados, la tecla ⁿ√x.',
    ],
    'pi': [
      'Para π con un número de dígitos elegido, la tecla π(N) (pi_precision).',
    ],
    'imaginary_unit': [
      'Los resultados complejos vuelven en términos de I — p. ej. solve(x² + 1 = 0) → x = ±i.',
    ],
    'euler_gamma': [
      'Inserta EulerGamma; para γ con un número de dígitos elegido, la tecla γ(N) (eulergamma_precision).',
    ],
    'infinity': [
      'Inserta el símbolo ∞; combínalo con `lim` o `∫` para comportamiento límite / impropio.',
    ],
    'sudoku_regular': [
      "En CrispMath, la variante clásica está en `lib/engine/sudoku.dart` "
          "como `SudokuVariant.regular`. El solucionador subyacente instancia "
          "una restricción `allDifferent` por fila, columna y caja (27 en "
          "total para el 9×9) y se las pasa a `dart_csp`.",
    ],
    'sudoku_x': [
      "En CrispMath, el Sudoku-X es `SudokuVariant.x` "
          "(`lib/engine/sudoku.dart`). El solucionador subyacente añade dos "
          "restricciones `allDifferent` adicionales al trío clásico "
          "fila/columna/caja: una por diagonal.",
    ],
    'sudoku_disjoint': [
      "En CrispMath, es `SudokuVariant.disjoint`. Para una cuadrícula N×N "
          "con cajas √N × √N, la restricción añade N superposiciones "
          "`allDifferent` más: una por posición dentro de la caja. El 8×8 se "
          "ofrece como una sola plantilla.",
    ],
    'sudoku_killer': [
      "En CrispMath, es `SudokuVariant.killer`. El solucionador subyacente "
          "superpone al trío clásico fila/columna/caja una restricción "
          "`allDifferent` por jaula y una restricción `suma = objetivo` por "
          "jaula. Se ofrecen las plantillas killer de 4×4 y 9×9.",
    ],
    'eq_op': [
      'Se convierte a Eq(2, 2) de SymEngine y se simplifica a True.',
      'Simbólico — permanece como ecuación cuando x es libre.',
    ],
    'ne_op': [
      'Se convierte a Ne(3, 4) de SymEngine.',
      'Valores iguales dan false.',
    ],
    'lt_op': [
      'Se convierte a Lt(2, 5) de SymEngine.',
      'No es estrictamente menor — use <= para no estricto.',
    ],
    'le_op': [
      'Se convierte a Le(5, 5) de SymEngine.',
      'Estrictamente mayor falla la prueba.',
    ],
    'gt_op': [
      'Se convierte a Gt(10, 3) de SymEngine.',
    ],
    'ge_op': [
      'Se convierte a Ge(5, 5) de SymEngine.',
    ],
    'and_op': [
      'Ambos predicados se cumplen → true.',
      'Un operando falso → false.',
    ],
    'or_op': [
      'Un operando verdadero es suficiente.',
    ],
    'not_op': [
      '4 no es primo → not false → true.',
      'Niega la igualdad.',
    ],
    'xor_op': [
      'Ambos verdaderos → xor es false.',
      'Exactamente uno verdadero → xor es true.',
    ],
    'if_cond': [
      '7 es primo → la condición es true → devuelve 100.',
      '2 no es > 5 → devuelve la rama else.',
    ],
  };

  @override
  String get settingsWorkedExamples => 'Biblioteca de ejemplos resueltos';
  @override
  String get libraryTitle => 'Biblioteca de la calculadora';
  @override
  String get librarySearchHint => 'Buscar funciones, constantes y unidades';
  @override
  String get librarySyntax => 'Sintaxis';
  @override
  String get libraryFunctions => 'Funciones';
  @override
  String get libraryConstants => 'Constantes';
  @override
  String get libraryUnits => 'Unidades';
  @override
  String get libraryRecent => 'Usados recientemente';
  @override
  String get libraryInsert => 'Insertar en la posición del cursor';
  @override
  String get resultGraph => 'Gráfica';
  @override
  String get resultFormats => 'Otros formatos';
  @override
  String get functionRefTitle => 'Referencia de funciones';
  @override
  String get functionRefSearchHint => 'Buscar funciones…';
  @override
  String get functionRefEmpty => 'Ninguna función coincide con este filtro.';
  @override
  String get functionRefSeeAlso => 'Véase también:';
  @override
  String get functionRefTryInCalculator => 'Probar en la Calculadora';
  @override
  String get functionRefOpenModule => 'Abrir el módulo';
  @override
  String get functionRefSeeWorkedExample => 'Ver ejemplo resuelto';
  @override
  String get functionRefCatCas => 'Álgebra y análisis';
  @override
  String get functionRefCatNumberTheory => 'Teoría de números';
  @override
  String get functionRefCatPrecision => 'Alta precisión';
  @override
  String get functionRefCatMatrix => 'Matrices';
  @override
  String get functionRefCatGraphing => 'Gráficos';
  @override
  String get functionRefCatStatistics => 'Estadística';
  @override
  String get functionRefCatConstraints => 'Restricciones';
  @override
  String get functionRefCatSudoku => 'Sudoku';
  @override
  String get functionRefCatUnits => 'Unidades';
  @override
  String get functionRefCatLogic => 'Lógica';
  @override
  String get settingsFunctionRef => 'Referencia de funciones';
  @override
  String get importDataTitle => 'Importar datos';
  @override
  String get importDataSubtitle =>
      'Pega un JSON de una exportación anterior para restaurar el '
      'historial, las variables, las funciones y los ajustes.';
  @override
  String get importDataWarning =>
      'Esto sobrescribe el historial actual, las variables y las '
      'funciones gráficas. No hay deshacer — copia primero el estado '
      'actual si quieres conservarlo.';
  @override
  String get importDataApply => 'Aplicar';
  @override
  String get importDataEmpty => 'Pega un JSON para importar.';
  @override
  String get importDataNotObject =>
      'El JSON debe ser un objeto (empieza con `{`).';
  @override
  String get importDataApplied => 'Importado';
  @override
  String get settingsImportData => 'Importar datos';
  @override
  String get userFunctionsTitle => 'Funciones definidas por el usuario';
  @override
  String get userFunctionsHelp =>
      'Luego se usa en cualquier cálculo, como f(3) + 1 o g(f(x))';
  @override
  String get userFunctionsForm =>
      'Escríbela como f(x) = x^2 + 1 o dist(a, b) = sqrt(a^2 + b^2)';
  @override
  String userFunctionsReserved(String name) =>
      '$name ya tiene un significado. Elige otro nombre.';
  @override
  String get userFunctionsAdd => 'Añadir';
  @override
  String get userFunctionsEdit => 'Editar';
  @override
  String get userFunctionsDelete => 'Eliminar';
  @override
  String get settingsUserFunctions => 'Funciones definidas por el usuario';
  @override
  String get onboardingSkip => 'Omitir';
  @override
  String get onboardingNext => 'Siguiente';
  @override
  String get onboardingDone => 'Entendido';
  @override
  String onboardingPage(int current, int total) => '$current / $total';
  @override
  String get onboardingKeypadTitle => 'Teclado con pestañas';
  @override
  String get onboardingKeypadBody =>
      'Cambia entre las pestañas Núm, Trig, Álgebra y Avanzado para '
      'encontrar la operación que necesitas. En ventanas más anchas '
      'todo el teclado cabe en una sola pantalla — sin pestañas.';
  @override
  String get onboardingHistoryTitle => 'Desplaza por el historial';
  @override
  String get onboardingHistoryBody =>
      'Cada cálculo se guarda. Desplázate hacia arriba para revisarlo, '
      'mantén pulsado para copiar o reutilizar, toca el icono de '
      'búsqueda para filtrar.';
  @override
  String get onboardingFunctionsTitle => 'Elegir una función';
  @override
  String get onboardingFunctionsBody =>
      'Las teclas «pasos» de la pestaña Álgebra '
      'explican la respuesta regla por regla.';
  @override
  String get onboardingAnalysisTitle => 'Centro de análisis';
  @override
  String get onboardingAnalysisBody =>
      'Estudio de curvas, planos, cónicas, gráficos 3D, estadística y '
      'el conversor de unidades están todos en la pestaña Análisis.';
  @override
  String get onboardingNotepadTitle => 'Bloc de notas';
  @override
  String get onboardingNotepadBody =>
      'Escribe matemáticas como un documento — una expresión por línea, '
      'resultados en la columna derecha. Define variables (tax = 0.085), '
      'referencia líneas anteriores y observa cómo todo se actualiza '
      'en tiempo real.';
  @override
  String get onboardingWorksheetTitle =>
      'Una calculadora que recuerda';
  @override
  String get onboardingWorksheetBody =>
      'Empieza con una hoja de trabajo: a = 3, f(x) = x² + a, f(4). Cambia a y todos los resultados y la gráfica vinculada se recalculan. Guarda un punto de control, compara, restaura y exporta toda la sesión.';
  @override
  String get onboardingTryWorksheet =>
      'Probar una hoja de trabajo en vivo';
  @override
  String get analysisLabsTitle =>
      'Laboratorio';
  @override
  String get aboutOurApps =>
      'Nuestras apps';
  @override
  String get aboutOurAppsIntro =>
      'Más apps del mismo desarrollador. Las apps en TestFlight son betas gratuitas: el enlace instala primero TestFlight de Apple.';
  @override
  String get aboutAppStore =>
      'App Store';
  @override
  String get aboutMacAppStore =>
      'Mac App Store';
  @override
  String get aboutTestFlight =>
      'TestFlight';
  @override
  String get aboutComingSoon =>
      'Próximamente';
  @override
  String get aboutThisApp =>
      'esta app';
  @override
  String get settingsReplayTour => 'Repetir la visita guiada';
  @override
  String get helpTitle => 'Ayuda';
  @override
  String get helpFunctionsHeading => 'Funciones soportadas';
  @override
  String get helpMatrixHeading => 'Sintaxis de matrices';
  @override
  String get helpStepsHeading => 'Soluciones paso a paso';
  @override
  String get helpMatrixBody =>
      'Escribe matrices con `;` para filas y `,` para celdas:\n\n    [1, 2; 3, 4]\n\nLa calculadora lo convierte internamente a `Matrix([[1, 2], [3, 4]])`. Operaciones: det, inv, transpose, rref, +, -, *.';
  @override
  String get helpStepsBody =>
      'Tres teclas de la pestaña Álgebra, con la palabra «pasos», muestran el cálculo paso a paso:\n\n  • d/dx para pasos de derivación\n  • solve para resolución de ecuaciones\n  • ∫ para integración indefinida\n\nCada vista muestra la regla aplicada en cada paso más la respuesta final.';

  @override
  String get constantsTitle => 'Referencia de constantes';
  @override
  String get constantsSearchHint => 'Buscar por símbolo, nombre o unidad…';
  @override
  String get constantsNoMatches =>
      'Ninguna constante coincide con este filtro.';
  @override
  String get constantsAllCategory => 'Todas';
  @override
  String get constantsCategoryMathematical => 'Matemáticas';
  @override
  String get constantsCategoryPhysical => 'Física';
  @override
  String get constantsCategoryChemistry => 'Química';
  @override
  String get constantsCategoryAstronomy => 'Astronomía';
  @override
  String get constantsCopyValue => 'Copiar valor';
  @override
  String constantsCopiedToast(String symbol) =>
      '$symbol copiado al portapapeles';
  @override
  String get settingsConstants => 'Referencia de constantes';
  @override
  String get settingsConstantsSubtitle =>
      'Matemáticas, física, química, astronomía';

  @override
  String get tabNum => 'Núm';
  @override
  String get tabTrig => 'Trig';
  @override
  String get tabCas => 'Álgebra';
  @override
  String get tabAdvanced => 'Avanzado';
  @override
  String get keypadGroupNumbers => 'Números';
  @override
  String get keypadGroupStatistics => 'Estadística y probabilidad';
  @override
  String get keypadGroupMatrices => 'Matrices y vectores';
  @override
  String get keypadGroupLogic => 'Comparaciones y lógica';
  @override
  String get keypadGroupPrimes => 'Primos y divisores';
  @override
  String get keypadGroupPolynomials => 'Polinomios';
  @override
  String get keypadGroupSpecial => 'Funciones especiales';
  @override
  String get keypadGroupDigits => 'Muchas cifras';
  @override
  String get keypadStepsCaption => 'pasos';
  @override
  String get tabVars => 'Variables';
  @override
  String get tabBasic => 'Básico';
  @override
  String get tabSymbolic => 'Simbólico';

  @override
  String? stepNote(StepNote note) {
    final p = note.params;
    switch (note.key) {
      case 'startEquation':
        return 'Partimos de la ecuación tal como está dada.';
      case 'moveRightSideOver':
        return 'Restar el lado derecho en ambos lados deja la ecuación en '
            'la forma estándar `expresión = 0`, lo que permite aplicar el '
            'solver lineal o cuadrático.';
      case 'noEqualsSign':
        return 'No hay `=` en la entrada; se trata como '
            '${p['body']} = 0.';
      case 'doesNotDependOn':
        return 'La ecuación no depende de ${p['var']}.';
      case 'solveFallthroughSymbolic':
        return 'No es una forma lineal o cuadrática estándar — la '
            'respuesta la calcula el solver simbólico.';
      case 'linearIdentifyCoefs':
        return 'Identifica el coeficiente principal y el término '
            'constante — esta es una ecuación lineal.';
      case 'moveConstant':
        return 'Pasa la constante al otro lado.';
      case 'divideByCoef':
        return 'Divide ambos lados entre el coeficiente principal para '
            'despejar ${p['var']}.';
      case 'quadraticIdentifyCoefs':
        return 'Lee los tres coeficientes en el polinomio. Tomamos a de '
            'la segunda derivada ÷ 2, b de la primera derivada en '
            '${p['var']} = 0, y c del polinomio en ${p['var']} = 0.';
      case 'discriminant':
        return 'El discriminante indica cuántas raíces reales hay: '
            'positivo → dos raíces reales distintas; cero → una raíz '
            'doble; negativo → dos raíces complejas conjugadas.';
      case 'quadFormulaApply':
        return 'Sustituye a, b y Δ en la fórmula cuadrática. El `±` '
            'entrega ambas raíces en un solo paso.';
      case 'integralPullMinusOut':
        return 'Saca el signo menos de la integral; el resto es '
            'simplemente ∫f.';
      case 'exprDoesNotDependOn':
        return '${p['expr']} no depende de ${p['var']}.';
      case 'integralIdentityPower1':
        return 'La regla de la potencia para n=1: sube el exponente a 2 '
            'y divide entre el nuevo exponente.';
      case 'integralLinearity':
        return 'La integración es lineal: la integral de una suma es la '
            'suma de las integrales.';
      case 'integralPullConstantOut':
        return 'Saca `${p['const']}` de la integral — las constantes '
            'se factorizan.';
      case 'integralReciprocalLog':
        return 'La integral de 1/${p['var']} es el logaritmo natural de '
            'su valor absoluto.';
      case 'integralPowerRule':
        return 'Sube el exponente en 1 y divide entre el nuevo '
            'exponente. Vale para cualquier constante n ≠ −1.';
      case 'uSubLinear':
        return 'Sea u = ${p['u']}; entonces du = '
            '(${p['slope']})·d${p['var']}.';
      case 'integralStandardAntideriv':
        return 'Usa la antiderivada estándar de ${p['fn']}.';
      case 'uSubLinearFn':
        return 'Sea u = ${p['u']}; entonces du = '
            '(${p['slope']})·d${p['var']}. La antiderivada de ${p['fn']} '
            'es la forma estándar, evaluada en u y dividida por la '
            'pendiente.';
      case 'ibpGeneral':
        return 'Sea u = ${p['u']} y dv = ${p['dv']}·d${p['var']}, así que v = ${p['v']}.';
      case 'ibpTwice':
        return 'Integrar por partes dos veces devuelve la misma integral; después se despeja.';
      case 'uSubGeneral':
        return 'Sea ${p['u']} = ${p['is']}, así que d${p['u']} = (${p['du']})·d${p['var']}.';
      case 'halfAngle':
        return 'Con t = tan(x/2), sin(x) = 2t/(1 + t²), cos(x) = (1 − t²)/(1 + t²) y dx = 2/(1 + t²)·dt: una fracción de polinomios.';
      case 'ownFunction':
        return 'Ninguna combinación de las funciones habituales tiene esta derivada; por eso la integral tiene su propia función.';
      case 'waveProducts':
        return 'Un producto de dos ondas es la semisuma de dos ondas, por ejemplo sin(a)·cos(b) = (sin(a + b) + sin(a − b))/2.';
      case 'ode.startingValues':
        return 'Se sustituyen los valores iniciales en la solución general y se despejan las constantes.';
      case 'ibpLnX':
        final v = p['var']!;
        return 'Sea u = ln($v), dv = d$v. Entonces du = (1/$v)·d$v y '
            'v = $v, así ∫u·dv = u·v − ∫v·du = $v·ln($v) − ∫1 d$v.';
      case 'ibpXTimesF':
        return 'Sea u = ${p['var']} (entonces du = d${p['var']}) y '
            'dv = ${p['right']}·d${p['var']}, dando v = ${p['v']}.';
      case 'ibpRepeated':
        return 'Sea u = ${p['u']} y dv = ${p['right']}·d${p['var']}. '
            'Entonces du = ${p['n']}·… (una potencia de ${p['var']} menos) '
            'y v = ${p['v']}, por lo que el nuevo integrando pierde una '
            'potencia de ${p['var']} — recursión.';
      case 'uSubNonlinear':
        return 'Sea u = ${p['u']}; entonces du = (${p['du']})·d${p['var']}. '
            'El integrando tiene la forma f(u)·du, así la sustitución '
            'lo convierte en ∫f(u) du = antiderivada estándar de ${p['fn']} '
            'evaluada en u'
            '${p['ratio'] == '1' ? '.' : ', multiplicada por el factor constante ${p['ratio']}.'}';
      case 'integralLogDerivative':
        return 'El numerador es (${p['ratio']})·(d/d${p['var']}[${p['den']}]), '
            'así que la integral es ${p['ratio']}·ln|${p['den']}|.';
      case 'partialFractions':
        return 'El denominador tiene raíces enteras distintas '
            '${p['roots']}. El método de cobertura da '
            'A_i = P(r_i) / Q\'(r_i) para cada raíz.';
      case 'partialFractionsIntegrate':
        return 'Cada término `A/(x-r)` se integra a A·ln|x-r|.';
      case 'trigArctanForm':
        return 'Iguala a² = ${p['aSq']}, así a = ${p['a']}. La forma '
            'estándar da (1/a)·arctan(${p['var']}/a).';
      case 'trigArcsinForm':
        return 'Iguala a² = ${p['aSq']}, así a = ${p['a']}. La forma '
            'estándar da arcsin(${p['var']}/a).';
      case 'integralFallthroughSymbolic':
        return 'Ninguna regla de libro de texto encaja con esta forma — '
            'la respuesta la calcula el integrador simbólico.';
      case 'diffIdentity':
        return 'La derivada de ${p['var']} con respecto a sí misma es 1.';
      case 'diffSumDifference':
        return 'Deriva cada término por separado; la derivación se '
            'distribuye sobre `+` y `−`.';
      case 'diffQuotient':
        return 'Para un cociente, el numerador queda `f′g − fg′` y el '
            'denominador se eleva al cuadrado.';
      case 'diffProduct':
        return 'Para un producto, deriva cada factor y suma las piezas '
            '— `(fg)′ = f′g + fg′`.';
      case 'diffPowerSimple':
        return 'Baja el exponente como coeficiente y reduce el exponente '
            'en 1.';
      case 'diffPowerChain':
        return 'Baja el exponente y redúcelo en 1, luego multiplica por '
            'la derivada de la base interna — ese factor '
            '`d/d${p['var']}[${p['base']}]` es la regla de la cadena.';
      case 'diffExponential':
        return 'Cuando la variable está en el exponente, la derivada es '
            'la misma expresión multiplicada por `ln(base)` y por la '
            'derivada del exponente.';
      case 'diffStandardSimple':
        return 'Aplica la derivada estándar de ${p['fn']}.';
      case 'diffStandardChain':
        return 'El argumento depende de ${p['var']}, así que multiplica '
            'por su derivada (regla de la cadena).';
      case 'diffFallthrough':
        return 'No se reconoce ningún patrón de regla de alto nivel para '
            'esta forma.';
    }
    return null;
  }
  // i18n sweep 2026-11-20
  @override
  String get helpGroupArithmetic => 'Aritmética';
  @override
  String get helpGroupAlgebraicCas => 'Álgebra (CAS)';
  @override
  String get helpGroupCalculus => 'Cálculo';
  @override
  String get helpGroupTrigElementary => 'Trigonometría y funciones elementales';
  @override
  String get helpGroupVectorTensor => 'Vectores y tensores';
  @override
  String get helpGroupMatrix => 'Matrices';
  @override
  String get helpFnArithmeticDesc => 'Sumar / restar / multiplicar / dividir';
  @override
  String get helpFnPowerDesc => 'Potencia: 2^10 = 1024';
  @override
  String get helpFnFactorialDesc => 'Factorial: 5! = 120';
  @override
  String get helpFnAbsDesc => 'Valor absoluto';
  @override
  String get helpFnSolveDesc => 'Resolver una ecuación para una variable';
  @override
  String get helpFnFactorDesc => 'Factorizar un polinomio';
  @override
  String get helpFnExpandDesc => 'Distribuir un producto / desarrollar una potencia';
  @override
  String get helpFnSimplifyDesc => 'Reducir e a su forma canónica';
  @override
  String get helpFnSubstDesc => 'Sustituir x por v en e';
  @override
  String get helpFnAnsDesc => 'Último resultado';
  @override
  String get helpFnDiffDesc => 'Derivada de f respecto de x';
  @override
  String get helpFnDiffStepsDesc => 'Igual, pero con la solución paso a paso';
  @override
  String get helpFnIntegralDesc => 'Integral indefinida (botón ∫)';
  @override
  String get helpFnDefiniteIntegralDesc => 'Integral definida mediante el diálogo ∫';
  @override
  String get helpFnIntegralStepsDesc => 'Integral indefinida con solución paso a paso';
  @override
  String get helpFnLimitDesc => 'Límite lateral / en ∞ (numérico)';
  @override
  String get helpFnTrigDesc => 'Funciones trigonométricas';
  @override
  String get helpFnInverseTrigDesc => 'Funciones trigonométricas inversas';
  @override
  String get helpFnHyperbolicDesc => 'Funciones hiperbólicas';
  @override
  String get helpFnLnDesc => 'Logaritmo natural';
  @override
  String get helpFnLogDesc => 'Logaritmo decimal; log(x, b) en base b';
  @override
  String get helpFnRootDesc => 'Raíz cuadrada y raíz n-ésima';
  @override
  String get helpFnConstantsDesc => 'Constantes habituales';
  @override
  String get helpFnDotDesc => 'Producto escalar';
  @override
  String get helpFnCrossDesc => 'Producto vectorial (vectores 3D)';
  @override
  String get helpFnNormDesc => 'Longitud euclídea';
  @override
  String get helpFnUnitDesc => 'Vector unitario';
  @override
  String get helpFnDetDesc => 'Determinante';
  @override
  String get helpFnInvDesc => 'Inversa';
  @override
  String get helpFnTransposeDesc => 'Traspuesta';
  @override
  String get helpFnMatrixOpsDesc => 'Sumar / multiplicar elemento a elemento';
  @override
  String get helpFnStatisticsDesc => 'Análisis → Estadística';
  @override
  String get helpFnNormalDesc => 'Densidad, función de distribución, cuantil (puntuación z)';
  @override
  String get helpFnBinomialDesc => 'Función de probabilidad, función de distribución, media, varianza';
  @override
  String get helpFnStatisticsName => 'Pantalla de estadística';
  @override
  String get helpFnNormalName => 'Normal';
  @override
  String get helpFnBinomialName => 'Binomial';
  @override
  String get calcIconCamera => 'Cámara';
  @override
  String get calcIconPhotoLibrary => 'Fototeca';
  @override
  String get calcOcrTakePhoto => 'Hacer foto';
  @override
  String get calcOcrSingleFormula => 'Una sola fórmula';
  @override
  String get calcOcrChooseFromGallery => 'Elegir de la galería';
  @override
  String get calcOcrDocumentPage => 'Página de documento';
  @override
  String get calcOcrDocumentPageSubtitle => 'Detectar el diseño y reconocer las zonas de fórmulas';
  @override
  String get calcOcrNoProviderConfiguredYet => 'Aún no hay ningún proveedor de OCR configurado.';
  @override
  String get calcOcrNoProviderConfigured => 'No hay ningún proveedor de OCR configurado.';
  @override
  String get calcOcrRecognizing => 'Reconociendo matemáticas…';
  @override
  String get calcOcrFailedClearer => 'Error de OCR: prueba con una imagen más nítida.';
  @override
  String get calcIconAnalyze => 'Analizar';
  @override
  String get calcIconSolve => 'Resolver';
  @override
  String get calcIconCopy => 'Copiar';
  @override
  String get calcIconStoreAsVariable => 'Guardar como variable';
  @override
  String get calcShareLink => 'Compartir enlace';
  @override
  String get calcLinkCopied => 'Enlace copiado';
  @override
  String get calcScanMath => 'Escanear matemáticas';
  @override
  String get calcWriteMath => 'Escribir matemáticas';
  @override
  String get calcIconHelpMode => 'Modo de ayuda';
  @override
  String get calcIconDisableHelpMode => 'Desactivar el modo de ayuda';
  @override
  String get calcIconPlainText => 'Texto sin formato';
  @override
  String varViewerClearAllTitle(String section) => 'Borrar todo: $section';
  @override
  String varViewerClearAllConfirm(String section) => '¿Seguro que quieres borrar todo en «$section»?';
  @override
  String varViewerClearAllTooltip(String section) => 'Borrar todo: $section';
  @override
  String get varViewerDeleteVariable => 'Eliminar variable';
  @override
  String get varViewerDeleteFunction => 'Eliminar función';
  @override
  String get stepsNarrate => 'Narrar';
  @override
  String get stepsNarrateWithAi => 'Narrar con IA';
  @override
  String get stepsResult => 'Resultado';
  @override
  String get stepsStep => 'Paso';
  @override
  String get stepsBecomes => 'se convierte en';
  @override
  String get stepsSolution => 'Solución';
  @override
  String get stepsOdeFallbackNote => 'Hay una solución completa paso a paso para EDO lineales con coeficientes constantes; la respuesta aparece arriba.';
  @override
  String get historyExplain => 'Explicar';
  @override
  String get historyExplainWithAi => 'Explicar con IA';
  @override
  String get historyIntegrationMethodNotRecorded => 'Integración (método no registrado)';
  @override
  String get cmdPaletteHint => 'Funciones, herramientas o pantallas';
  @override
  String get cmdPaletteNoResults => 'No se encontraron comandos';
  @override
  String get unitConvError => 'Error';
  @override
  String get unitConvSwap => 'Intercambiar';
  @override
  String get unitConvDimArea => 'Área';
  @override
  String get unitConvDimVolume => 'Volumen';
  @override
  String get converterCurrency => 'Moneda';
  @override
  String get converterData => 'Datos';
  @override
  String get converterEnergy => 'Energía';
  @override
  String get converterPower => 'Potencia';
  @override
  String get converterPressure => 'Presión';
  @override
  String get converterFuel => 'Consumo';
  @override
  String get userFunctionsAddFunction => 'Añadir función';
  @override
  String get graphPlotType => 'Tipo de gráfica';
  @override
  String get graphModeParametric => 'Paramétrica';
  @override
  String get graphModePolar => 'Polar';
  @override
  String get graphModeImplicit => 'Implícita';
  @override
  String get graphModeVectorField => 'Campo vectorial';
  @override
  String get graphBounds => 'Límites del gráfico';
  @override
  String get graphBoundsXMin => 'x mínimo';
  @override
  String get graphBoundsXMax => 'x máximo';
  @override
  String get graphBoundsYMin => 'y mínimo';
  @override
  String get graphBoundsYMax => 'y máximo';
  @override
  String get graphBoundsInvalid => 'Introduce límites x e y finitos y crecientes.';
  @override
  String get graphApplyBounds => 'Aplicar límites';
  @override
  String graphFitFailed(String error) => 'No se pudo ajustar el gráfico: $error';
  @override
  String get graphFit => 'Ajustar gráfico';
  @override
  String get graphUndoChange => 'Deshacer cambio del gráfico';
  @override
  String get graphTraceCurve => 'Recorrer curva';
  @override
  String get graphValueTable => 'Tabla de valores';
  @override
  String graphLinkedSlot(int slot, String document) => 'Vinculado Y$slot: $document';
  @override
  String get graphMissingDocument => 'Documento no encontrado';
  @override
  String graphTraceSlot(int slot) => 'Recorrer Y$slot';
  @override
  String get graphTraceHint => 'Toca o arrastra una curva. Usa ← / → para avanzar.';
  @override
  String get graphToolPoint => 'Punto';
  @override
  String get graphToolTangent => 'Tangente';
  @override
  String get graphToolArea => 'Área';
  @override
  String get graphSlope => 'pendiente';
  @override
  String get graphAreaToAxis => 'hasta el eje x';
  @override
  String graphAreaToSlot(int slot) => 'hasta Y$slot';
  @override
  String get graphAreaNone => 'aquí no hay área finita';
  @override
  String get graphSaveImage => 'Guardar como imagen';
  @override
  String get graphImageFailed => 'No se pudo guardar la imagen.';
  @override
  String get graphDataPoints => 'Puntos de datos…';
  @override
  String get graphDataHint => 'Un punto por línea, por ejemplo de una hoja de cálculo: 1; 2,5';
  @override
  String get graphDataInvalid => 'Cada línea necesita uno o dos números.';
  @override
  String graphDataCount(int n) => '$n puntos';
  @override
  String get graphDataShow => 'Mostrar los puntos';
  @override
  String get graphFitCurve => 'Ajustar una curva';
  @override
  String get graphFitLinear => 'Recta';
  @override
  String get graphFitQuadratic => 'Parábola';
  @override
  String get graphFitCubic => 'Cúbica';
  @override
  String get graphFitExponential => 'Exponencial';
  @override
  String get graphFitLogarithmic => 'Logarítmica';
  @override
  String get graphFitPower => 'Potencia';
  @override
  String graphPlayParameter(String name) => 'Animar $name';
  @override
  String graphPauseParameter(String name) => 'Detener $name';
  @override
  String graphParameterValue(String name) => 'Valor de $name';
  @override
  String get graphTraceWaiting => 'Recorrido: esperando muestras';
  @override
  String get graphUndefined => 'indefinido';
  @override
  String keypadFace(String key) => key == 'to' ? 'en' : 'unidad';
  @override
  String? keypadSpokenLabel(String key) => switch (key) {
        'to' => 'convertir a',
        'units' => 'unidades',
        '⌫' => 'retroceso',
        '±' => 'más o menos',
        '√' => 'raíz cuadrada',
        '∛' => 'raíz cúbica',
        'ⁿ√' => 'raíz enésima',
        '^' => 'elevado a',
        '×' => 'por',
        '÷' => 'dividido entre',
        '·' => 'por',
        'π' => 'pi',
        'e' => 'número de Euler',
        '∞' => 'infinito',
        '°' => 'grados',
        'φ' => 'fi',
        '∫ dx' => 'integral',
        'd/dx' => 'derivada',
        '∫⌄' => 'integral con selector de límites',
        'd/dx⌄' => 'derivación paso a paso',
        'solve⌄' => 'resolver paso a paso',
        'Ans' => 'última respuesta',
        'EXE' => 'calcular',
        '=' => 'igual',
        'C' => 'borrar',
        _ => null,
      };
  @override
  String? keypadKeyHint(String key) => switch (key) {
        '±' => 'Incertidumbre, p. ej. 5 ± 0.2',
        'to' => 'Convertir, p. ej. 5 km to mi o 255 to hex',
        '°' => 'Grados, p. ej. sin(30°)',
        'units' => 'Elegir una unidad',
        'C' => 'Borrar la entrada',
        'Ans' => 'Insertar la última respuesta',
        '%' => 'Porcentaje: 20% = 0,2; 50 + 10% = 55',
        '/' => 'Dividir',
        '*' => 'Multiplicar',
        '-' => 'Restar',
        '+' => 'Sumar',
        '.' => 'Punto decimal',
        '(' => 'Paréntesis de apertura',
        ')' => 'Paréntesis de cierre',
        'x' => 'Insertar la variable x',
        '^' => 'Potencia, p. ej. x^2',
        'frac' => 'Plantilla de fracción (numerador sobre denominador)',
        'solve⌄' => 'Resolver una ecuación paso a paso',
        'd/dx⌄' => 'Derivar paso a paso',
        '∫⌄' => 'Integrar paso a paso',
        '=' => 'Signo igual para ecuaciones, p. ej. x^2 = 4',
        ',' => 'Separador de argumentos, p. ej. gcd(12, 18)',
        'f(x)' => 'Insertar una función guardada',
        _ => null,
      };
  @override
  String keypadTooltipExample(String example) => 'p. ej. $example';
  @override
  String keypadTooltipShortcut(String keys) => 'Atajo: $keys';
  @override
  String get keypadTabNumHint => 'Dígitos, operaciones básicas, potencias, raíces y π';
  @override
  String get keypadTabTrigHint => 'Funciones trigonométricas, hiperbólicas, logarítmicas y exponenciales';
  @override
  String get keypadTabCasHint => 'Resolver, factorizar, desarrollar, simplificar, derivadas, integrales y límites';
  @override
  String get keypadTabAdvancedHint => 'Estadística, matrices, comparaciones, teoría de números, polinomios y funciones especiales';
  @override
  String get keypadTabVarsHint => 'Variables y funciones guardadas';
  @override
  String get statsDataLabel => 'Datos';
  @override
  String get statsDataSeparators => 'Separados por espacios, puntos y coma o saltos de línea';
  @override
  String get statsPaste => 'Pegar';
  @override
  String get statsPasteFromClipboard => 'Pegar desde el portapapeles';
  @override
  String statsError(String error) => 'Error: $error';
  @override
  String get statsFullPrecision => 'Precisión completa';
  @override
  String get statsFullPrecisionTitle => 'Resumen con precisión completa';
  @override
  String statsFullPrecisionBody(String mean, String median, String stddev) => 'Media: $mean\nMediana: $median\nDesviación estándar muestral: $stddev';
  @override
  String get statsEnterAtLeastOne => 'Introduce al menos un número arriba.';
  @override
  String get statsBestFitLine => 'Recta de mejor ajuste:';
  @override
  String statsSlopeA(String value) => 'Pendiente a = $value';
  @override
  String statsInterceptB(String value) => 'Ordenada en el origen b = $value';
  @override
  String statsBestFitPolynomial(int degree) => 'Polinomio de mejor ajuste (grado $degree):';
  @override
  String get statsBestFitExponential => 'Exponencial de mejor ajuste:';
  @override
  String statsRSquaredLogSpace(String value) => 'R² (escala log.) = $value';
  @override
  String get statsModelLinear => 'Lineal';
  @override
  String get statsModelPolynomial => 'Polinómica';
  @override
  String get statsModelExponential => 'Exponencial';
  @override
  String get statsDegreeLabel => 'Grado: ';
  @override
  String get statsXValues => 'Valores de x';
  @override
  String get statsYValues => 'Valores de y';
  @override
  String get statsNormalDistribution => 'Distribución normal';
  @override
  String get statsMeanMu => 'media μ';
  @override
  String get statsStddevSigma => 'desv. est. σ';
  @override
  String get statsXForCdf => 'x para la FDA';
  @override
  String get statsPForQuantile => 'p para el cuantil';
  @override
  String get statsNormalPrompt => 'Introduce μ y σ > 0 para calcular valores de la normal.';
  @override
  String get statsQuantileP => 'cuantil(p)';
  @override
  String get statsStudentTDistribution => 'Distribución t de Student';
  @override
  String get statsDegreesOfFreedomNu => 'Grados de libertad ν';
  @override
  String get statsIntervalLowerBound => 'Límite inferior del intervalo';
  @override
  String get statsIntervalUpperBound => 'Límite superior del intervalo';
  @override
  String get statsTIntervalProbability => 'P(inferior ≤ T ≤ superior)';
  @override
  String get statsTPrompt => 'Introduce un entero positivo ν y límites finitos con inferior ≤ superior.';
  @override
  String get statsBinomialDistribution => 'Distribución binomial';
  @override
  String get statsTrialsN => 'n (ensayos)';
  @override
  String get statsSuccessP => 'p (éxito)';
  @override
  String get statsBinomialPrompt => 'Introduce n ≥ 0 y 0 ≤ p ≤ 1 para calcular valores binomiales.';
  @override
  String get statsStddevShort => 'Desv. est.';
  @override
  String get statsRejectH0 => 'Se rechaza H₀ al nivel α (los datos son incompatibles con H₀).';
  @override
  String get statsFailToRejectH0 => 'No se rechaza H₀ al nivel α (los datos son compatibles con H₀).';
  @override
  String get statsSampleData => 'Datos de la muestra';
  @override
  String get statsHypothesizedMeanLabel => 'Media hipotética μ₀';
  @override
  String get statsSampleMean => 'Media muestral x̄';
  @override
  String get statsSampleStddev => 'Desv. est. muestral s';
  @override
  String get statsSampleSize => 'Tamaño de la muestra n';
  @override
  String get statsHypothesizedMu => 'μ₀ hipotética';
  @override
  String get statsTStatistic => 'Estadístico t';
  @override
  String get statsDegreesOfFreedom => 'Grados de libertad';
  @override
  String get statsPValueTwoSided => 'Valor p (bilateral)';
  @override
  String get statsPValueUpperTail => 'Valor p (cola superior)';
  @override
  String get statsPValueLowerTail => 'Valor p (cola inferior)';
  @override
  String get statsPValueUpper => 'Valor p (superior)';
  @override
  String get statsPValueLower => 'Valor p (inferior)';
  @override
  String statsSampleN(int n) => 'Muestra $n';
  @override
  String get statsMean1 => 'Media₁ x̄₁';
  @override
  String get statsMean2 => 'Media₂ x̄₂';
  @override
  String get statsStddev1 => 'Desv. est.₁ s₁';
  @override
  String get statsStddev2 => 'Desv. est.₂ s₂';
  @override
  String get statsSizes => 'Tamaños n₁, n₂';
  @override
  String get statsTStatisticWelch => 'Estadístico t (Welch)';
  @override
  String get statsDfWelch => 'gl (Welch-Satterthwaite)';
  @override
  String get statsBefore => 'Antes';
  @override
  String get statsAfter => 'Después';
  @override
  String get statsMeanDifference => 'Diferencia media';
  @override
  String get statsStddevOfDiffs => 'Desv. est. de las diferencias';
  @override
  String get statsPairsN => 'Pares n';
  @override
  String get statsGroupsLabel => 'Grupos (uno por línea)';
  @override
  String get statsGroupsHelper => 'Cada línea es un grupo, separado por comas o espacios.';
  @override
  String statsGroupLabel(int index, int size) => 'Grupo $index (n=$size)';
  @override
  String statsGroupMean(String value) => 'media $value';
  @override
  String get statsGrandMean => 'Media global';
  @override
  String get statsSsBetween => 'SC entre';
  @override
  String get statsSsWithin => 'SC dentro';
  @override
  String get statsDfBetweenWithin => 'gl (entre, dentro)';
  @override
  String get statsMsBetween => 'CM entre';
  @override
  String get statsMsWithin => 'CM dentro';
  @override
  String get statsFStatistic => 'Estadístico F';
  @override
  String get statsContingencyLabel => 'Tabla de contingencia (una fila por línea)';
  @override
  String get statsContingencyHelper => 'Cada línea es una fila, separada por comas o espacios.';
  @override
  String get statsChiSquareStatistic => 'Estadístico χ²';
  @override
  String get statsGrandTotal => 'Total general';
  @override
  String get statsFisherCellsLabel => 'Celdas 2×2: a, b, c, d';
  @override
  String get statsFisherCellsHelper => 'Fila 1 = [a, b]; fila 2 = [c, d].';
  @override
  String statsCell(String cell, int row, int col) => '$cell (fila$row,col$col)';
  @override
  String get statsPObserved => 'P(observado)';
  @override
  String get statsSignHelper => 'Se descartan los pares con diferencia cero.';
  @override
  String get statsPositives => 'Positivos (antes > después)';
  @override
  String get statsNegatives => 'Negativos (antes < después)';
  @override
  String get statsTies => 'Empates (excluidos)';
  @override
  String get statsEffectiveN => 'n efectivo';
  @override
  String get statsWilcoxonHelper => 'Valor p por aproximación normal; fiable para n ≳ 10.';
  @override
  String get statsRankSum => 'Suma de rangos R₁';
  @override
  String get statsZStatistic => 'Estadístico z';
  @override
  String get statsObservedCounts => 'Frecuencias observadas';
  @override
  String get statsExpectedCounts => 'Frecuencias esperadas';
  @override
  String get statsTestOneSampleT => 't de una muestra';
  @override
  String get statsTestTwoSampleT => 't de dos muestras (Welch)';
  @override
  String get statsTestPairedT => 't pareada';
  @override
  String get statsTestAnova => 'ANOVA (un factor)';
  @override
  String get statsTestChiSquareGof => 'χ² de bondad de ajuste';
  @override
  String get statsTestChiSquareIndependence => 'χ² de independencia';
  @override
  String get statsTestFisherExact => 'Exacta de Fisher 2×2';
  @override
  String get statsTestPairedSign => 'Signos pareada';
  @override
  String get statsTestWilcoxon => 'Suma de rangos de Wilcoxon';
  @override
  String get statsSignificanceLevel => 'Nivel de significación α';
  @override
  String statsValueCount(int n) => n == 1 ? '1 valor' : '$n valores';
  @override
  String statsLeftOut(String items) => 'No es un número, omitido: $items';
  @override
  String get statsNotANumber => 'No es un número';
  @override
  String statsLengthMismatch(int a, int b) => 'Ambas listas necesitan la misma cantidad de valores (ahora $a y $b).';
  @override
  String statsNeedValues(int n) => 'Introduzca al menos $n valores.';
  @override
  String statsSignificant(String alpha) => 'Estadísticamente significativo con α = $alpha';
  @override
  String statsNotSignificant(String alpha) => 'No es estadísticamente significativo con α = $alpha';
  @override
  String get statsOutOfRange => 'Fuera de rango';
  @override
  String statsDragChart(String name) => 'Arrastre en el gráfico para cambiar $name.';
  @override
  String get statsDragInterval => 'Arrastre en el gráfico para mover los límites.';
  @override
  String get statsPredictAt => 'Predecir y para x';
  @override
  String get statsXMustDiffer => 'Todos los valores de x son iguales: no hay pendiente.';
  @override
  String get statsYPositive => 'Un ajuste exponencial necesita valores de y mayores que 0.';
  @override
  String get statsChartHistogram => 'Histograma con diagrama de caja';
  @override
  String get statsChartScatter => 'Diagrama de dispersión con curva ajustada';
  @override
  String get statsChartDistribution => 'Distribución con la probabilidad sombreada';
  @override
  String get statsDistNormal => 'Normal';
  @override
  String get statsDistStudent => 't de Student';
  @override
  String get statsDistBinomial => 'Binomial';
  @override
  String get statsTestPicker => 'Prueba';
  @override
  String get conicNotAConicSentence => 'No es una cónica.';
  @override
  String get conicHint => 'Una ecuación en x e y de grado 2 como máximo, como x²/9 + y²/4 = 1';
  @override
  String get conicGeneralForm => 'Forma general';
  @override
  String get conicFoci => 'Focos';
  @override
  String get conicFocus => 'Foco';
  @override
  String get conicVertices => 'Vértices';
  @override
  String get conicVertex => 'Vértice';
  @override
  String get conicDirectrix => 'Directriz';
  @override
  String get conicAsymptotes => 'Asíntotas';
  @override
  String get conicLines => 'Rectas';
  @override
  String get conicSinglePoint => 'Punto aislado';
  @override
  String get conicNoPoints => 'Sin puntos reales';
  @override
  String get conicPlotLabel => 'Gráfica de la cónica';
  @override
  String get planeHint => 'Una ecuación en x, y y z sin potencias, como x + 2y − 2z = 6';
  @override
  String get planeParametricForm => 'Forma paramétrica';
  @override
  String get planeParallelDirections => 'Las dos direcciones son paralelas: no generan un plano.';
  @override
  String get planeViewLabel => 'El plano en el espacio';
  @override
  String get conicEquationHeading => 'Ecuación:';
  @override
  String conicType(String kind) => 'Tipo: $kind';
  @override
  String conicRotationAngle(String radians, String degrees) => 'Ángulo de rotación θ = $radians rad ($degrees°)';
  @override
  String conicCenter(String x, String y) => 'Centro: ($x, $y)';
  @override
  String conicSemiTransverseAxis(String value) => 'Semieje transverso a = $value';
  @override
  String conicSemiConjugateAxis(String value) => 'Semieje conjugado b = $value';
  @override
  String conicSemiMajorAxis(String value) => 'Semieje mayor a = $value';
  @override
  String conicSemiMinorAxis(String value) => 'Semieje menor b = $value';
  @override
  String conicEccentricity(String value) => 'Excentricidad e = $value';
  @override
  String get conicKindCircle => 'Circunferencia';
  @override
  String get conicKindEllipse => 'Elipse';
  @override
  String get conicKindParabola => 'Parábola';
  @override
  String get conicKindHyperbola => 'Hipérbola';
  @override
  String get conicKindDegenerate => 'Cónica degenerada';
  @override
  String get conicKindNotAConic => 'No es una cónica';
  @override
  String get planeCoordinateFormHeading => 'Forma general:';
  @override
  String planeNormalVector(String vector) => 'Vector normal n = $vector';
  @override
  String planeUnitNormal(String vector) => 'Normal unitario n₀ = $vector';
  @override
  String planeHessianNormalForm(String value) => 'Forma normal de Hesse: n₀·x = $value';
  @override
  String planeSignedDistance(String value) => 'Distancia con signo al origen: $value';
  @override
  String get planeAxisIntercepts => 'Intersecciones con los ejes:';
  @override
  String planeAxisIntercept(String axis, String point) => 'eje $axis: $point';
  @override
  String planeAxisParallel(String axis) => 'eje $axis: paralelo (sin intersección)';
  @override
  String get planePointP => 'Punto P';
  @override
  String get planeDirectionU => 'Dirección U';
  @override
  String get planeDirectionV => 'Dirección V';
  @override
  String get curveAllSlotsFullTitle => 'Todas las ranuras de funciones están ocupadas';
  @override
  String get curveWhichFunctionReplace => '¿Qué función quieres reemplazar?';
  @override
  String curveReplacedSlot(int slot) => 'Y$slot reemplazada';
  @override
  String get curveNoSavedFunctions => 'No hay funciones guardadas';
  @override
  String get curveSelectFromSaved => 'Elegir entre las funciones guardadas';
  @override
  String get curveSaveAsFunction => 'Guardar como función';
  @override
  String get valueTableTitle => 'Tabla de valores';
  @override
  String get valueTableFrom => 'Desde';
  @override
  String get valueTableTo => 'Hasta';
  @override
  String get valueTableStep => 'Paso';
  @override
  String get valueTableGenerateFailed => 'No se pudieron generar los valores. Revisa el intervalo y la expresión.';
  @override
  String get valueTableBadInterval => 'Usar números con Desde ≤ Hasta y Paso > 0.';
  @override
  String get valueTableTooManyRows =>
      'Elegir un paso mayor: una tabla admite hasta 501 filas.';
  @override
  String get valueTableCopied => 'Tabla copiada';
  @override
  String get valueTableCopyTable => 'Copiar';
  @override
  String get valueTableCsvCopied => 'CSV copiado';
  @override
  String get valueTableCopyCsv => 'Como CSV';
  @override
  String get matrixEdTitle => 'Matriz';
  @override
  String get matrixEdRows => 'Filas';
  @override
  String get matrixEdColumns => 'Columnas';
  @override
  String get matrixEdInsert => 'Insertar matriz';
  @override
  String get matrixEdInsertAs => 'o insertar';
  @override
  String get matrixEdDeterminant => 'Determinante';
  @override
  String get matrixEdInverse => 'Inversa';
  @override
  String get matrixEdTranspose => 'Traspuesta';
  @override
  String get matrixEdRowReduced => 'Forma escalonada reducida';
  @override
  String get matrixEdEigenvalues => 'Valores propios';
  @override
  String get matrixEdEigenvectors => 'Vectores propios';
  @override
  String get matrixEdNeedsSquare => 'Necesita tantas filas como columnas';
  @override
  String get matrixEdFewerRows => 'Menos filas';
  @override
  String get matrixEdMoreRows => 'Más filas';
  @override
  String get matrixEdFewerColumns => 'Menos columnas';
  @override
  String get matrixEdMoreColumns => 'Más columnas';
  @override
  String matrixEdCell(int row, int column) => 'Fila $row, columna $column';
  @override
  String stepRule(String rule) => stepRuleName(rule, 'es');
  @override
  String get scene3DQuadricCustom => 'Cuádrica (personalizada)';
  @override
  String get scene3DShortCone => 'Cono';
  @override
  String get scene3DShortCylinder => 'Cilindro';
  @override
  String get scene3DShortParaboloid => 'Paraboloide';
  @override
  String get scene3DShortHyperboloid1 => 'Hiperboloide (1)';
  @override
  String get scene3DShortHyperboloid2 => 'Hiperboloide (2)';
  @override
  String constraintsMagicSolveFailed(String error) => 'Error al resolver el cuadrado mágico: $error';
  @override
  String constraintsPackingHeader(int width, int height) => 'Empaquetado · $width × $height';
  @override
  String constraintsSubcircuitHeader(int count) => 'Subcircuito · $count nodos';
  @override
  String constraintsTourHeader(int count) => 'Ruta · $count nodos';
  @override
  String constraintsMoreSolutions(int count) => '… +$count más';
  @override
  String get graph3DNoFiniteValues => 'No hay valores finitos en la malla muestreada.';
  @override
  String get moduleHelpIconLabel => 'Ayuda';
  @override
  String notepadDisplayDocName(String name) => RegExp(r'^Untitled( \d+)?$').hasMatch(name) ? '$notepadDefaultDocName${name.substring(8)}' : name;
  @override
  String notepadCopyName(String name) => '$name (copia)';
  @override
  String notepadTemplateName(String id, String fallback) => switch (id) {'budget' => 'Calculadora de presupuesto', 'homework' => 'Ayuda para deberes', 'unit_conversion' => 'Hoja de conversión de unidades', 'statistics' => 'Análisis de datos', 'physics' => 'Informe de laboratorio de física', _ => fallback};
  @override
  String notepadTemplateText(String text) => const <String, String>{'Income': 'Ingresos', 'Expenses': 'Gastos', 'Balance': 'Saldo', 'Problem 1': 'Problema 1', 'Problem 2': 'Problema 2', 'Problem 3': 'Problema 3', 'Write the equation here': 'Escribe aquí la ecuación', 'Score: count correct answers above': 'Puntuación: cuenta las respuestas correctas de arriba', 'Length': 'Longitud', 'Weight': 'Peso', 'Temperature': 'Temperatura', 'Use the unit converter for temperature (offset units)': 'Usa el conversor de unidades para la temperatura (unidades con desplazamiento)', 'Speed': 'Velocidad', 'Data': 'Datos', 'Enter your values as assignments': 'Introduce tus valores como asignaciones', 'Summary': 'Resumen', 'Constants': 'Constantes', 'Measurements': 'Mediciones', 'Enter measured values': 'Introduce los valores medidos', 'Calculations': 'Cálculos', 'Kinetic energy': 'Energía cinética', 'Potential energy': 'Energía potencial', 'Total energy': 'Energía total'}[text] ?? text;
  @override
  String notepadLineCount(int n) => n == 1 ? '1 línea' : '$n líneas';
  @override
  String get notepadWelcomeSample => 'Ejemplo de bienvenida';
  @override
  String get notepadAdd => 'Añadir';
  @override
  String get notepadNew => 'Nuevo';
  @override
  String get notepadSearchHint => 'Buscar…';
  @override
  String notepadSearchShownHidden(int shown, int hidden) => '$shown visibles · $hidden ocultos';
  @override
  String notepadSearchMatches(int n) => '$n coincidencias';
  @override
  String get notepadCloseSearch => 'Cerrar búsqueda';
  @override
  String get notepadCamera => 'Cámara';
  @override
  String get notepadTakePhoto => 'Hacer foto';
  @override
  String get notepadSingleFormula => 'Una sola fórmula';
  @override
  String get notepadPhotoLibrary => 'Fototeca';
  @override
  String get notepadChooseFromGallery => 'Elegir de la galería';
  @override
  String get notepadDocumentPage => 'Página de documento';
  @override
  String get notepadDocumentPageSubtitle => 'Detectar el diseño y reconocer las fórmulas por OCR';
  @override
  String get notepadNoOcrProvider => 'No hay ningún proveedor de OCR configurado.';
  @override
  String get notepadOcrFailed => 'Falló el OCR.';
  @override
  String get notepadAiTranslate => 'Traducir con IA';
  @override
  String get notepadAiDescribePrompt => 'Describe las matemáticas en lenguaje natural:';
  @override
  String get notepadAiHint => 'p. ej. «derivada de x al cubo menos 4x»';
  @override
  String get notepadScanMath => 'Escanear matemáticas';
  @override
  String get notepadWriteMath => 'Escribir matemáticas';
  @override
  String get notepadExportPdf => 'Exportar PDF';
  @override
  String get notepadExportMenu => 'Exportar';
  @override
  String get notepadExamplesMenu => 'Plantillas y ejemplos';
  @override
  String get notepadExportAsPdf => 'Exportar como PDF';
  @override
  String get notepadLatexInput => 'Entrada LaTeX';
  @override
  String get notepadChecked => 'Activado';
  @override
  String get notepadUnchecked => 'Desactivado';
  @override
  String get notepadNotes => 'Notas';
  @override
  String get notepadPinned => 'Fijado';
  @override
  String get notepadExpandSection => 'Expandir sección';
  @override
  String get notepadCollapseSection => 'Contraer sección';
  @override
  String get notepadExpand => 'Expandir';
  @override
  String get notepadCollapse => 'Contraer';
  @override
  String notepadHiddenLines(int n) => '$n ocultas';
  @override
  String get notepadLinkToGraph => 'Vincular línea al gráfico';
  @override
  String notepadLineHint(int n) => 'línea $n';
  @override
  String get notepadDragToReorder => 'Arrastra para reordenar';
  @override
  String get notepadCopy => 'Copiar';
  @override
  String get notepadExplainWithAi => 'Explicar con IA';
  @override
  String get notepadBlocked => 'Bloqueado';
  @override
  String get notepadCircularReference => 'Referencia circular';
  @override
  String get notepadCurrentDocument => 'Documento actual';
  @override
  String get notepadDocument => 'Documento';
  @override
  String get notepadConfirmRename => 'Confirmar cambio de nombre';
  @override
  String get notepadCancelRename => 'Cancelar cambio de nombre';
  @override
  String get notepadKindVariable => 'Variable';
  @override
  String get notepadKindFunction => 'Función';
  @override
  String get notepadKindConstant => 'Constante';
  @override
  String settingsWorkflowOpenFailed(String error) => 'No se pudo abrir el flujo de trabajo: $error';
  @override
  String get settingsOcrModelsTitle => 'Modelos de OCR matemático';
  @override
  String get settingsOcrModelsSubtitle => 'Descargar modelos para reconocer ecuaciones';
  @override
  String get settingsDiagnosticPassed => 'Superado';
  @override
  String get settingsDiagnosticFailed => 'Fallido';
  @override
  String get bannerDownloadAppSemantic => 'Descargar la app';
  @override
  String get actionCopy => 'Copiar';
  @override
  String get examplesSearchSemantic => 'Buscar';
  @override
  String resultEvidenceOriginalDomain(String domain) => 'Dominio original: $domain';
  @override
  String get aboutFullPrivacyPolicy => 'Política de privacidad completa';
  @override
  String get aboutSourceCode => 'Código fuente:';
  @override
  String get crashReportsTitle => 'Informes de fallos';
  @override
  String crashReportsCount(int count) => 'Informes de fallos ($count)';
  @override
  String get crashReportsSubtitle => 'Revisar y enviar: ningún dato sale sin tu intervención';
  @override
  String get crashReportOnGitHub => 'Informar en GitHub';
  @override
  String get crashSendEmail => 'Enviar correo';
  @override
  String get assistMathTitle => 'Asistente matemático';
  @override
  String get assistMathSubtitle => 'Traduce una pregunta, revisa la expresión y luego calcula.';
  @override
  String get assistOpenAssistant => 'Abrir asistente';
  @override
  String get assistSettingsSaved => 'Ajustes de CrispAssist guardados';
  @override
  String assistConfigured(String model) => 'Configurado ($model)';
  @override
  String get assistNotConfigured => 'Sin configurar';
  @override
  String get assistCollapse => 'Contraer';
  @override
  String get assistExpand => 'Expandir';
  @override
  String get assistDescription => 'CrispAssist explica resultados y traduce lenguaje natural a la sintaxis del motor. Nunca calcula respuestas: todas las matemáticas pasan por SymEngine. Usas tu propia clave de API.';
  @override
  String get assistApiKey => 'Clave de API';
  @override
  String get assistModel => 'Modelo';
  @override
  String get assistStop => 'Detener';
  @override
  String get assistDismiss => 'Descartar';
  @override
  String get assistStepNarration => 'Narración de pasos';
  @override
  String get syncDialogTitle => 'Sincronización en la nube';
  @override
  String get syncSettingsConfigured => 'Configurada · transfiere copias del espacio de trabajo';
  @override
  String get syncSettingsOff => 'Desactivada · el trabajo local no necesita cuenta';
  @override
  String get syncReplaceTitle => '¿Reemplazar la copia en la nube?';
  @override
  String get syncReplaceBody => 'Sube el espacio de trabajo de este dispositivo como copia en la nube. Descarga primero para revisar el trabajo de otro dispositivo.';
  @override
  String get syncUploadBackup => 'Subir copia';
  @override
  String get syncUploaded => 'Copia en la nube subida.';
  @override
  String get syncUploadFailed => 'Error al subir a la nube. Comprueba tu conexión, luego descarga y revisa la copia más reciente antes de volver a intentarlo.';
  @override
  String get syncNoBackup => 'No hay ninguna copia en la nube.';
  @override
  String get syncBackupLoaded => 'Copia en la nube cargada para revisión.';
  @override
  String get syncReadFailed => 'No se pudo leer la copia en la nube. Comprueba tu conexión e inténtalo de nuevo.';
  @override
  String get syncAccountCreatedConfirm => 'Cuenta creada. Revisa tu correo para confirmarla antes de iniciar sesión.';
  @override
  String get syncAccountCreatedSignedIn => 'Cuenta creada. Has iniciado sesión.';
  @override
  String get syncSignedIn => 'Sesión iniciada. Ya puedes descargar o subir una copia en la nube.';
  @override
  String get syncSignUpFailed => 'Error al registrarse. Comprueba tus datos y la conexión e inténtalo de nuevo.';
  @override
  String get syncSignInFailed => 'Error al iniciar sesión. Comprueba tu correo y contraseña e inténtalo de nuevo.';
  @override
  String get syncConfigured => 'La sincronización en la nube está configurada. Inicia sesión para transferir tu espacio de trabajo.';
  @override
  String get syncConfigureFailed => 'No se pudo configurar la sincronización en la nube. Comprueba tu conexión e inténtalo de nuevo.';
  @override
  String get syncConfigureFormatError => 'Introduce una URL de proyecto HTTPS y una clave pública (publishable o anon).';
  @override
  String get syncConfigureSaveFailed => 'La sincronización está conectada, pero no se pudieron guardar sus ajustes. Vuelve a configurarla tras reiniciar.';
  @override
  String get syncSignedOut => 'Sesión cerrada. Tu espacio de trabajo sigue guardado en este dispositivo.';
  @override
  String get syncSignOutFailed => 'Error al cerrar sesión. Comprueba tu conexión e inténtalo de nuevo.';
  @override
  String get syncSignedOutLocally => 'Sesión cerrada en este dispositivo. El servidor no pudo confirmar el cierre; comprueba tu conexión antes de volver a iniciar sesión.';
  @override
  String get syncWorking => 'La sincronización en la nube está en curso';
  @override
  String get syncConnectFailed => 'La sincronización no pudo conectarse. Inténtalo de nuevo cuando estés en línea.';
  @override
  String get syncReady => 'La sincronización en la nube está lista.';
  @override
  String get syncNotConfigured => 'La sincronización no está configurada. Introduce los ajustes públicos del proyecto para continuar.';
  @override
  String get syncOffBody => 'La sincronización en la nube está desactivada. Tu trabajo se queda en este dispositivo. Las hojas locales, los puntos de control y los archivos de copia funcionan sin cuenta. Configura tu propio proyecto solo si quieres copias en la nube.';
  @override
  String get syncProjectUrl => 'URL del proyecto de Supabase';
  @override
  String get syncPublicKey => 'Clave pública (publishable o anon)';
  @override
  String get syncConfigureButton => 'Configurar la sincronización';
  @override
  String get syncEmail => 'Correo electrónico';
  @override
  String get syncPassword => 'Contraseña';
  @override
  String get syncLogIn => 'Iniciar sesión';
  @override
  String get syncSignUp => 'Registrarse';
  @override
  String syncLoggedInAs(String email) => 'Sesión iniciada como $email';
  @override
  String get syncPull => 'Descargar';
  @override
  String get syncPush => 'Subir';
  @override
  String get syncSignOut => 'Cerrar sesión';
  @override
  String get backupDialogTitle => 'Copias del espacio de trabajo';
  @override
  String backupFailed(String error) => 'Error en la copia de seguridad: $error';
  @override
  String get backupWorksheetsImported => 'Hojas importadas; las versiones en conflicto se conservan por separado.';
  @override
  String get backupWorkspaceRestored => 'Espacio de trabajo restaurado. El trabajo anterior está en «Espacio de trabajo anterior».';
  @override
  String get backupIntro => 'Guarda una copia portátil en Archivos, iCloud Drive u otro proveedor. Ábrela en otro dispositivo para transferir tu trabajo. La sincronización automática en la nube requiere un backend configurado.';
  @override
  String backupContents(int worksheets, int checkpoints) => '$worksheets hojas y $checkpoints puntos de control en esta copia.';
  @override
  String get backupRestoreExplanation => '«Importar hojas» mantiene los ajustes y gráficos actuales y conserva ambas versiones de los documentos modificados. «Reemplazar espacio de trabajo» restaura todos los ajustes, historial, funciones, gráficos y hojas guardados. Antes se guarda una copia de recuperación.';
  @override
  String backupDocRows(String name, int rows) => '$name: $rows filas';
  @override
  String get backupSave => 'Guardar copia';
  @override
  String get backupOpen => 'Abrir copia';
  @override
  String get backupNoRecovery => 'No hay ninguna copia de recuperación.';
  @override
  String get backupPreviousWorkspace => 'Espacio de trabajo anterior';
  @override
  String get backupImportWorksheets => 'Importar hojas';
  @override
  String get backupReplaceWorkspace => 'Reemplazar espacio de trabajo';
  @override
  String handwritingInitFailed(String error) => 'Error al inicializar el modelo: $error';
  @override
  String get handwritingTermsTitle => 'Condiciones de uso del modelo';
  @override
  String handwritingTermsBody(String model, String terms) => '$model se ofrece bajo $terms. Revisa sus condiciones y confirma que tu uso las cumple antes de descargarlo.';
  @override
  String get handwritingAcceptTerms => 'Aceptar condiciones del modelo';
  @override
  String get handwritingSendTitle => '¿Enviar el dibujo a la nube?';
  @override
  String handwritingSendBody(String model) => 'Tu dibujo se enviará a $model para su reconocimiento. Revisa la expresión devuelta antes de usarla.';
  @override
  String get handwritingSendAction => 'Enviar dibujo';
  @override
  String get handwritingNotRecognized => 'No se pudo reconocer el dibujo. Prueba con trazos más claros o escribe la expresión directamente.';
  @override
  String handwritingRecognitionFailed(String error) => 'Error de reconocimiento: $error';
  @override
  String get handwritingTitle => 'Escribir matemáticas';
  @override
  String get handwritingChooseModel => 'Elegir modelo de escritura a mano';
  @override
  String get handwritingNoModel => 'No hay ningún modelo de escritura disponible. Abre «Modelos» para configurar uno.';
  @override
  String get handwritingCloudNote => 'El reconocimiento en la nube solo envía tu dibujo tras confirmarlo.';
  @override
  String get handwritingLocalNote => 'El reconocimiento se ejecuta en este dispositivo. Un modelo sin caché puede necesitar una descarga.';
  @override
  String get handwritingReviewNote => 'El reconocimiento puede equivocarse. Revisa y edita la expresión antes de usarla.';
  @override
  String get handwritingCanvas => 'Lienzo de escritura a mano';
  @override
  String get handwritingModels => 'Modelos';
  @override
  String get handwritingRecognize => 'Reconocer';
  @override
  String get ocrRecognizedExpression => 'Expresión reconocida';
  @override
  String get ocrCamera => 'Cámara';
  @override
  String get ocrEditBeforeInsert => 'Edítala si hace falta antes de insertarla';
  @override
  String get ocrHideRawOutput => 'Ocultar salida sin procesar';
  @override
  String get ocrShowRawOutput => 'Mostrar salida sin procesar';
  @override
  String get ocrRawOutput => 'Salida sin procesar';
  @override
  String get ocrLicenseTermsTitle => 'Condiciones de licencia';
  @override
  String ocrLicenseTermsBody(String license) => 'Este modelo tiene la licencia $license.\n\nAl descargarlo, confirmas que usarás estos pesos del modelo solo con fines no comerciales.';
  @override
  String get ocrLicenseAppNotRestricted => 'La app en sí no tiene restricciones: esto solo se aplica a los pesos del modelo.';
  @override
  String get ocrAcceptDownload => 'Acepto: descargar';
  @override
  String ocrModelDownloaded(String name) => '$name descargado';
  @override
  String ocrDownloadFailed(String name) => 'Error en la descarga: $name';
  @override
  String get ocrModelsTitle => 'Modelos de OCR';
  @override
  String get ocrModelsWebTitle => 'Modelos de OCR (web)';
  @override
  String get ocrWebCacheNote => 'Los modelos se guardan en la caché del navegador (IndexedDB).';
  @override
  String get ocrAvailableModels => 'Modelos disponibles';
  @override
  String get ocrDiskUsageSemantic => 'Uso de disco';
  @override
  String ocrDiskUsage(String mb) => 'Uso de disco: $mb MB';
  @override
  String get ocrActiveProvider => 'Proveedor activo';
  @override
  String get ocrActive => 'Activo';
  @override
  String get ocrInactive => 'Inactivo';
  @override
  String get ocrTagCloud => 'nube';
  @override
  String get ocrTagApiKey => 'clave de API';
  @override
  String get ocrTagOnDevice => 'en el dispositivo';
  @override
  String get ocrNoModelActiveSemantic => 'Ningún modelo activo';
  @override
  String get ocrNoModelActive => 'Ningún modelo activo: descarga uno abajo';
  @override
  String get ocrCatPrintedMath => 'Matemáticas impresas';
  @override
  String get ocrCatHandwrittenMath => 'Matemáticas manuscritas';
  @override
  String get ocrCatTextDetection => 'Detección de texto';
  @override
  String get ocrCatTextRecognition => 'Reconocimiento de texto';
  @override
  String get ocrCatLayoutDetection => 'Detección de diseño';
  @override
  String get ocrCatVisionLanguage => 'Visión-lenguaje';
  @override
  String get ocrQualBestQuality => 'Máxima calidad';
  @override
  String get ocrQualChineseEnglish => 'chino+inglés';
  @override
  String get ocrQual91Langs => '91 idiomas';
  @override
  String get ocrQualRecommended => 'recomendado';
  @override
  String get ocrQualNonCommercialOptional => 'no comercial, opcional';
  @override
  String get ocrQualFast1B => 'rápido, 1B';
  @override
  String get ocrDownloaded => 'Descargado';
  @override
  String get ocrNotDownloaded => 'No descargado';
  @override
  String get ocrCached => 'En caché';
  @override
  String get ocrNotCached => 'Sin caché';
  @override
  String get ocrWithdrawLicense => 'Retirar el consentimiento de licencia';
  @override
  String get ocrReviewLicenseToEnable => 'Revisar licencia para activar';
  @override
  String get ocrReviewLicense => 'Revisar licencia';
  @override
  String get ocrPauseDownload => 'Pausar descarga';
  @override
  String get ocrDeleteModel => 'Eliminar modelo';
  @override
  String get ocrResumeDownload => 'Reanudar descarga';
  @override
  String get ocrDownloadModel => 'Descargar modelo';
  @override
  String get licenseNonCommercialTitle => 'Licencia de modelo no comercial';
  @override
  String get licenseTermsTitle => 'Condiciones de licencia del modelo';
  @override
  String get licenseOpen => 'Abrir licencia';
  @override
  String get licenseRead => 'Leer la licencia';
  @override
  String get licenseDecline => 'Rechazar';
  @override
  String get licenseAccept => 'Acepto estas condiciones';
  // end i18n sweep 2026-11-20
}
