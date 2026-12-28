// lib/localization/locales/de.dart
//
// German strings for [AppLocalizations].

part of '../app_localizations.dart';

class DeLocalizations implements AppLocalizations {
  const DeLocalizations();

  @override
  String get navCalculator => 'Rechner';
  @override
  String get navNotepad => 'Rechenblock';
  @override
  String get notepadDefaultDocName => 'Unbenannt';
  @override
  String get notepadAddLine => 'Zeile hinzufügen';
  @override
  String get notepadDeleteLine => 'Zeile löschen';
  @override
  String get notepadDocumentMenu => 'Dokumentmenü';
  @override
  String get notepadThisDocument => 'Dieses Dokument';
  @override
  String get notepadNewDocument => 'Neues Dokument';
  @override
  String get notepadOpenWelcomeSample => 'Willkommen-Beispiel öffnen';
  @override
  String get notepadRecalculateAll => 'Alles neu berechnen';
  @override
  String get notepadRename => 'Umbenennen';
  @override
  String get notepadDuplicate => 'Duplizieren';
  @override
  String get notepadCopyAsMarkdown => 'Als Markdown kopieren';
  @override
  String get notepadDeleteDocument => 'Dokument löschen';
  @override
  String get notepadUndo => 'Rückgängig';
  @override
  String get notepadLineDeleted => 'Zeile gelöscht';
  @override
  String get menuAboutApp => 'Über CrispMath';
  @override
  String get menuSettingsEllipsis => 'Einstellungen …';
  @override
  String get menuFile => 'Ablage';
  @override
  String get menuView => 'Darstellung';
  @override
  String get menuTools => 'Werkzeuge';
  @override
  String get menuHelp => 'Hilfe';
  @override
  String get menuCommandPalette => 'Befehlspalette …';
  @override
  String get menuWorkspaceBackups => 'Arbeitsbereich-Backups …';
  @override
  String get menuSync => 'Synchronisieren …';
  @override
  String historyStored(String what) => 'Gespeichert: $what';
  @override
  String historyDefined(String what) => 'Definiert: $what';
  @override
  String notepadDocumentDeleted(String name) => 'Dokument „$name" gelöscht';
  @override
  String get notepadCopiedAsMarkdown => 'Als Markdown kopiert';
  @override
  String get notepadCopyResult => 'Ergebnis kopieren';
  @override
  String get notepadCopyAsLatex => 'Als LaTeX kopieren';
  @override
  String get notepadCopiedResult => 'Ergebnis kopiert';
  @override
  String get notepadCopiedAsLatex => 'Als LaTeX kopiert';
  @override
  String get notepadEmptyTitle => 'Noch keine Dokumente';
  @override
  String get notepadEmptyBody =>
      'Lege ein neues Dokument an oder öffne das Willkommen-Beispiel.';
  @override
  String notepadFreeVars(String names) => 'Ohne Wert: $names';
  @override
  String notepadBlockedBy(String alias) => 'Blockiert durch $alias';
  @override
  String notepadCycle(String path) => 'Zyklus: $path';
  @override
  String notepadUnknownImport(String name) =>
      'Unbekannter Import: „$name" nicht in globalen Variablen';
  @override
  String notepadInvalidImport(String name) => 'Ungültiger Importname: „$name"';
  @override
  String get notepadEmptyImportList => 'Leere Importliste';
  @override
  String notepadUseDirective(String code) => 'Use-Anweisung: $code';
  @override
  String get notepadManageTitle => 'Rechenblöcke verwalten';
  @override
  String get notepadManageNotepads => 'Rechenblöcke verwalten…';
  @override
  String get notepadOpenDocument => 'Öffnen';
  @override
  String get notepadOpenFile => 'Arbeitsblattdatei öffnen';
  @override
  String get notepadSaveFile => 'Arbeitsblattdatei speichern';
  @override
  String get notepadFileSaved => 'Arbeitsblatt gespeichert';
  @override
  String get notepadFileOpenFailed =>
      'Arbeitsblatt konnte nicht geöffnet werden';
  @override
  String get notepadFileSaveFailed =>
      'Arbeitsblatt konnte nicht gespeichert werden';
  @override
  String get notepadExportAsJson => 'Als JSON exportieren';
  @override
  String get notepadImportFromJson => 'Aus JSON importieren';
  @override
  String get notepadImport => 'Importieren';
  @override
  String get notepadImportJsonHint => 'Hier ein Rechenblock-JSON einfügen…';
  @override
  String get notepadJsonCopied =>
      'Rechenblock-JSON in die Zwischenablage kopiert';
  @override
  String notepadJsonImported(String name) => '„$name" importiert';
  @override
  String get notepadJsonImportFailed =>
      'Import fehlgeschlagen: kein gültiges Rechenblock-JSON';
  @override
  String graphAlreadyPlotted(String name) => 'Schon gezeichnet als $name';
  @override
  String get graphErrorEmpty => 'Funktion ist leer';
  @override
  String get graphErrorUnbalanced =>
      'Klammern unausgewogen — die Funktion kann nicht gezeichnet werden';
  @override
  String get graphErrorNoVariable =>
      'Darin kommt weder x noch y vor, es gibt also nichts zu zeichnen';
  @override
  String graphErrorNoFunction(String name) => 'Eine Funktion $name gibt es noch nicht. $name(x) = x^2 legt eine an';
  @override
  String graphErrorNoPoint(String names) => 'Einen Punkt $names gibt es noch nicht. A = (1, 2) legt einen an';
  @override
  String get graphLength => 'Länge';
  @override
  String get figurePoint => 'Punkt';
  @override
  String get figureSegment => 'Strecke';
  @override
  String get figureLine => 'Gerade';
  @override
  String get figureTriangle => 'Dreieck';
  @override
  String get figureCircle => 'Kreis';
  @override
  String get graphErrorUnreadable =>
      'Das lässt sich nicht zeichnen. Versuche y = 2x + 1, x^2 + y^2 = 9 oder (3, 4)';
  @override
  String get graphInputHint => '2x + 1, x^2 + y^2 = 9 oder (3, 4)';
  @override
  String get graphErrorTrailingOperator =>
      'Funktion endet mit einem Operator — bitte rechte Seite ergänzen';
  @override
  String get navGraphing => 'Graphen';
  @override
  String get navAnalysis => 'Analyse';
  @override
  String get navSettings => 'Einstellungen';

  @override
  String get historyHere => 'Hier erscheint der Berechnungsverlauf.';
  @override
  String get keypadShow => 'Tastenfeld einblenden';
  @override
  String get keypadHide => 'Tastenfeld ausblenden';
  @override
  String get graphOptions => 'Graph-Optionen';
  @override
  String get startTry => 'Beispiele';
  @override
  String get startTour => 'Tour starten';
  @override
  String get inputAsText => 'Als Text eingeben';
  @override
  String get inputAsFormula => 'Als Formel eingeben';
  @override
  String get historyAsText => 'Verlauf als Text zeigen';
  @override
  String get historyAsFormulas => 'Verlauf als Formeln zeigen';
  @override
  String get historyLabel => 'Verlauf:';
  @override
  String get clearButton => 'C';
  @override
  String get clearHistory => 'Verlauf löschen';
  @override
  String get clearHistoryConfirm =>
      'Alle Einträge aus dem Berechnungsverlauf entfernen?';
  @override
  String get searchHistory => 'Verlauf durchsuchen';
  @override
  String get searchHistoryHint => 'Verlauf filtern…';
  @override
  String get historyNoMatches => 'Keine passenden Einträge.';

  @override
  String get graphSampling => 'Graph wird aktualisiert';
  @override
  String get graphSamplingFailed =>
      'Der Graph konnte nicht aktualisiert werden.';
  @override
  String get graphNoRealValues =>
      'Keine reellen Werte in diesem Bereich. Prüfe den Ausdruck oder wähle einen anderen Bereich.';
  @override
  String graphShow(String name) => '$name zeigen';
  @override
  String graphHide(String name) => '$name ausblenden';
  @override
  String get graphRetry => 'Erneut versuchen';
  @override
  String get functionActions => 'Funktionsaktionen';
  @override
  String get functionEdit => 'Bearbeiten';
  @override
  String get functionRemove => 'Entfernen';
  @override
  String get allSlotsFull =>
      'Alle Funktionsplätze sind belegt. Bitte erst eine Funktion löschen.';
  @override
  String get clearAllFunctions => 'Alle Funktionen löschen';
  @override
  String get clearAllFunctionsConfirm =>
      'Sind Sie sicher, dass Sie alle gezeichneten Funktionen löschen möchten?';
  @override
  String get cancel => 'Abbrechen';
  @override
  String get clearAll => 'Alle löschen';
  @override
  String get zoomIn => 'Vergrößern';
  @override
  String get zoomOut => 'Verkleinern';
  @override
  String get resetView => 'Ansicht zurücksetzen';
  @override
  String get showKeypad => 'Tastatur einblenden';
  @override
  String get hideKeypad => 'Tastatur ausblenden';
  @override
  String get showAnnotations => 'Nullstellen & Extrema einblenden';
  @override
  String get hideAnnotations => 'Nullstellen & Extrema ausblenden';
  @override
  String get analyzeFunctions => 'Funktionen analysieren';
  @override
  String get selectFunctionToAnalyze => 'Zu analysierende Funktion wählen';
  @override
  String get plotButton => 'Zeichnen';
  @override
  String get moduleCurveSketching => 'Kurvendiskussion';
  @override
  String get moduleCurveSketchingSubtitle =>
      'Vollständige Analyse einer Funktion f(x)';
  @override
  String get modulePlanes => 'Ebenen';
  @override
  String get modulePlanesSubtitle =>
      'In Koordinaten- oder Parameterform';
  @override
  String get moduleConics => 'Kegelschnitte';
  @override
  String get moduleConicsSubtitle =>
      'Kreise, Ellipsen, Parabeln, Hyperbeln';
  @override
  String get moduleTriangle => 'Dreieck';
  @override
  String get moduleTriangleSubtitle => 'Alle Seiten und Winkel aus drei Werten';
  @override
  String get trianglePrompt => 'Geben Sie drei Werte ein, mindestens eine Seite. A ist der Winkel gegenüber von a.';
  @override
  String get triangleImpossible => 'Ein solches Dreieck gibt es nicht.';
  @override
  String get triangleConflict => 'Diese Werte passen nicht zusammen. Drei genügen.';
  @override
  String get triangleTwo => 'Zwei Dreiecke passen:';
  @override
  String get triangleKind => 'Art';
  @override
  String get triangleAcute => 'Spitzwinklig';
  @override
  String get triangleObtuse => 'Stumpfwinklig';
  @override
  String get triangleRight => 'Rechtwinklig';
  @override
  String get triangleIsosceles => 'Gleichschenklig';
  @override
  String get triangleEquilateral => 'Gleichseitig';
  @override
  String get triangleArea => 'Flächeninhalt';
  @override
  String get trianglePerimeter => 'Umfang';
  @override
  String get triangleHeights => 'Höhen';
  @override
  String get triangleInradius => 'Inkreisradius';
  @override
  String get triangleCircumradius => 'Umkreisradius';
  @override
  String get trianglePlotLabel => 'Zeichnung des Dreiecks';
  @override
  String get moduleStatistics => 'Statistik';
  @override
  String get moduleStatisticsSubtitle =>
      'Kennwerte, Regression, Verteilungen';
  @override
  String get module3DTitle => '3D-Grafik';
  @override
  String get module3DSubtitle =>
      'Flächen z = f(x, y)';
  @override
  String get module3DFunctionLabel => 'f(x, y)';
  @override
  String get module3DRangeLabel => 'Bereich';
  // -- P9-A2 --
  @override
  String get module3DScene => '3D-Szene';
  @override
  String get module3DSceneSubtitle =>
      'Ebenen, Geraden, Kugeln, Quadriken';
  @override
  String get scene3DEditPlane => 'Ebene bearbeiten';
  @override
  String get scene3DPlane => 'Ebene';
  @override
  String get scene3DLine => 'Gerade';
  @override
  String get scene3DSphere => 'Kugel';
  @override
  String get scene3DColor => 'Farbe';
  @override
  String get scene3DAdd => 'Hinzufügen';
  @override
  String get scene3DSave => 'Speichern';
  @override
  String get scene3DDelete => 'Löschen';
  @override
  String get scene3DHide => 'Ausblenden';
  @override
  String get scene3DShow => 'Einblenden';

  // -- P9-A3 --
  @override
  String get scene3DAddObject => 'Objekt hinzufügen';
  @override
  String get scene3DEquation => 'Gleichung';
  @override
  String get scene3DEquationHint => 'Eine Gleichung in x, y und z, etwa x + y + 2z = 2, x² + y² + z² = 9 oder z = sin(x)·cos(y)';
  @override
  String get scene3DEditSurface => 'Fläche bearbeiten';
  @override
  String get scene3DName => 'Name';
  @override
  String scene3DNoPoints(String names) =>
      'Nichts zu zeichnen: Zahlen, Funktionen und $names verwenden';
  @override
  String get scene3DAddLine => 'Gerade hinzufügen';
  @override
  String get scene3DEditLine => 'Gerade bearbeiten';
  @override
  String get scene3DAddSphere => 'Kugel hinzufügen';
  @override
  String get scene3DEditSphere => 'Kugel bearbeiten';
  @override
  String get scene3DLinePointDir => 'Punkt + Richtung';
  @override
  String get scene3DLineTwoPoints => 'Zwei Punkte';
  @override
  String get scene3DLinePoint => 'Punkt';
  @override
  String get scene3DLineDirection => 'Richtung';
  @override
  String get scene3DLineFirstPoint => 'Erster Punkt';
  @override
  String get scene3DLineSecondPoint => 'Zweiter Punkt';
  @override
  String get scene3DLineZeroDirection =>
      'Richtungsvektor darf nicht null sein (oder zwei verschiedene Punkte wählen)';
  @override
  String get scene3DSphereCenter => 'Mittelpunkt';
  @override
  String get scene3DSphereRadius => 'Radius';
  @override
  String get scene3DSpherePositiveRadius => 'Radius muss größer als null sein';

  // -- P9-A4 --
  @override
  String get scene3DIntersectionsEmpty =>
      'Zwei oder mehr Objekte hinzufügen, um Schnittmengen zu sehen';
  @override
  String scene3DIntersectionsTitle(int n) =>
      n == 1 ? '1 Schnittmenge' : '$n Schnittmengen';
  @override
  String get intersectionPoint => 'Punkt';
  @override
  String get intersectionTwoPoints => 'Zwei Punkte';
  @override
  String get intersectionLine => 'Gerade';
  @override
  String get intersectionCircle => 'Kreis';
  @override
  String intersectionReason(String key) {
    switch (key) {
      case 'parallelPlanes':
        return 'Ebenen sind parallel (kein Schnitt)';
      case 'coincidentPlanes':
        return 'Ebenen fallen zusammen';
      case 'lineParallelToPlane':
        return 'Gerade verläuft parallel zur Ebene (kein Schnitt)';
      case 'lineInPlane':
        return 'Gerade liegt in der Ebene';
      case 'sphereMissesPlane':
        return 'Ebene berührt die Kugel nicht';
      case 'degeneratePlane':
        return 'Degenerierte Ebene (Nullnormalvektor)';
      case 'parallelLines':
        return 'Geraden sind parallel (kein Schnitt)';
      case 'coincidentLines':
        return 'Geraden fallen zusammen';
      case 'skewLines':
        return 'Geraden sind windschief (treffen sich nicht)';
      case 'lineMissesSphere':
        return 'Gerade berührt die Kugel nicht';
      case 'degenerateLine':
        return 'Degenerierte Gerade (Nullrichtung)';
      case 'spheresApart':
        return 'Kugeln liegen zu weit auseinander';
      case 'sphereInsideSphere':
        return 'Eine Kugel liegt in der anderen';
      case 'coincidentSpheres':
        return 'Kugeln sind identisch';
      case 'numericalFailure':
        return 'Numerischer Grenzfall (leicht andere Werte versuchen)';
      // P9-A5b: plane × quadric → conic.
      case 'circle':
        return 'Kreis';
      case 'ellipse':
        return 'Ellipse';
      case 'parabola':
        return 'Parabel';
      case 'hyperbola':
        return 'Hyperbel';
      case 'degenerateConic':
        return 'Degenerierter Kegelschnitt (Geradenpaar oder Punkt)';
      case 'noConic':
        return 'Ebene verfehlt die Quadrik';
      case 'planeOnQuadric':
        return 'Ebene liegt auf der Quadrik';
      default:
        return key;
    }
  }

  // -- P9-A5 --
  @override
  String get scene3DAddQuadric => 'Quadrik hinzufügen';
  @override
  String get scene3DEditQuadric => 'Quadrik bearbeiten';
  @override
  String get scene3DQuadricKind => 'Typ';
  @override
  String get scene3DQuadricSemiAxes => 'Halbachsen';
  @override
  String get scene3DQuadricPositiveSemiAxes =>
      'Halbachsen müssen positiv sein (a, b, c > 0)';
  @override
  String get quadricKindEllipsoid => 'Ellipsoid';
  @override
  String get quadricKindCone => 'Elliptischer Kegel';
  @override
  String get quadricKindCylinder => 'Elliptischer Zylinder';
  @override
  String get quadricKindParaboloid => 'Elliptisches Paraboloid';
  @override
  String get quadricKindHyperboloid1 => 'Einschaliges Hyperboloid';
  @override
  String get quadricKindHyperboloid2 => 'Zweischaliges Hyperboloid';

  // -- P9-A5c.3 --
  @override
  String get conicOpenIn3DScene => 'In 3D-Szene öffnen';
  // -- P9-A6 --
  @override
  String get scene3DAddParametricSurface => 'Parametrische Fläche hinzufügen';
  @override
  String get scene3DEditParametricSurface => 'Parametrische Fläche bearbeiten';
  @override
  String get scene3DAddParametricCurve => 'Parametrische Kurve hinzufügen';
  @override
  String get scene3DEditParametricCurve => 'Parametrische Kurve bearbeiten';
  @override
  String get scene3DParametricSurface => 'Parametrische Fläche';
  @override
  String get scene3DParametricCurve => 'Parametrische Kurve';

  @override
  String get moduleUnitConverterTitle => 'Einheitenumrechner';
  @override
  String get moduleUnitConverterSubtitle =>
      'Währung, Länge, Energie und mehr';
  @override
  String get sectionVariables => 'Variablen';
  @override
  String get sectionGraphFunctions => 'Graphfunktionen';
  @override
  String get funcCtxShowOnGraph => 'Im Graphen anzeigen';
  @override
  String get funcCtxAnalyze => 'Kurvendiskussion';
  @override
  String get funcCtxDifferentiate => 'Ableiten';
  @override
  String get funcCtxIntegrate => 'Integrieren';
  @override
  String get funcCtxSolve => 'Lösen f(x) = 0';
  @override
  String get funcCtxCopy => 'Ausdruck kopieren';
  @override
  String get settingsGroupAppearance => 'Darstellung';

  @override
  String get settingsGroupData => 'Daten';

  @override
  String get settingsGroupRecognition => 'Scannen und Assistent';


  @override
  String get funcEditorAnalyzeTooltip => 'Diese Funktion analysieren';
  @override
  String get unitDimLength => 'Länge';
  @override
  String get unitDimTime => 'Zeit';
  @override
  String get unitDimMass => 'Masse';
  @override
  String get unitDimTemperature => 'Temperatur';
  @override
  String get unitDimVelocity => 'Geschwindigkeit';
  @override
  String get unitDimAngle => 'Winkel';
  @override
  String get planeAnalysisTitle => 'Ebenenanalyse';
  @override
  String get planeRepCoordinate => 'Koordinaten';
  @override
  String get planeRepParametric => 'Parametrisch';
  @override
  String get curveResultDerivatives => 'Ableitungen';
  @override
  String get curveResultYIntercept => 'Y-Achsenabschnitt';
  @override
  String get curveResultRoots => 'Nullstellen';
  @override
  String get curveResultExtrema => 'Extrema (Minima/Maxima)';
  @override
  String get curveResultInflectionPoints => 'Wendepunkte';
  @override
  String get extremumSaddlePoint => 'Sattelpunkt';
  @override
  String get curveNone => 'Keine';
  @override
  String curveSearched(String from, String to) =>
      'Gesucht von x = $from bis $to; außerhalb kann es weitere geben.';
  @override
  String get curveEnterFunctionOfX =>
      'Eine Funktion von x eingeben, zum Beispiel x^3 - 3x.';
  @override
  String get extremumLocalMinimum => 'Lokales Minimum';
  @override
  String get extremumLocalMaximum => 'Lokales Maximum';
  @override
  String get extremumCriticalPoint => 'Kritischer Punkt';
  @override
  String get statisticsTitle => 'Statistik';
  @override
  String get statsTabDescriptive => 'Deskriptiv';
  @override
  String get statsTabRegression => 'Regression';
  @override
  String get statsTabDistributions => 'Verteilungen';
  @override
  String get statsTabTests => 'Tests';
  @override
  String get statsDescCount => 'Anzahl';
  @override
  String get statsDescSum => 'Summe';
  @override
  String get statsDescMean => 'Mittelwert';
  @override
  String get statsDescMedian => 'Median';
  @override
  String get statsDescMode => 'Modus';
  @override
  String get statsDescMin => 'Min';
  @override
  String get statsDescMax => 'Max';
  @override
  String get statsDescRange => 'Spannweite';
  @override
  String get statsDescVariance => 'Varianz';
  @override
  String get statsDescStddev => 'Standardabweichung';
  @override
  String get statsDescQ1 => 'Q1';
  @override
  String get statsDescQ3 => 'Q3';
  @override
  String get statsDescIqr => 'IQR';
  @override
  String get helpGroupProbability => 'Wahrscheinlichkeit';
  @override
  String get helpFnRrefDescription => 'Reduzierte Stufenform (Gauß-Jordan)';

  @override
  String get settingsTitle => 'Einstellungen';
  @override
  String get settingsNumberFormat => 'Zahlendarstellung';
  @override
  String settingsNumberFormatDecimalPlaces(int n) => 'Nachkommastellen: $n';
  @override
  String get settingsAutoBindSolve =>
      'Lösungen als Variablen behalten';
  @override
  String get settingsAutoBindSolveSubtitle =>
      'Nach solve(gleichung, x) steht x für die Lösung.';
  @override
  String get settingsNumberFormatInteger => 'Ganzzahl (129)';
  @override
  String get settingsNumberFormatOneDecimal => 'Eine Nachkommastelle (129,0)';
  @override
  String get settingsNumberFormatTwoDecimal => 'Zwei Nachkommastellen (129,00)';
  @override
  String get settingsLanguage => 'Sprache';
  @override
  String get settingsLanguageEnglish => 'English';
  @override
  String get settingsLanguageGerman => 'Deutsch';
  @override
  String get settingsLanguageFrench => 'Français';
  @override
  String get settingsLanguageSpanish => 'Español';
  @override
  String get settingsTheme => 'Erscheinungsbild';
  @override
  String get settingsThemeSystem => 'Systemeinstellung';
  @override
  String get settingsThemeLight => 'Hell';
  @override
  String get settingsThemeDark => 'Dunkel';
  @override
  String get aboutTitle => 'Über CrispMath';
  @override
  String get aboutTagline => 'Symbolischer CAS-Rechner basierend auf SymEngine';
  @override
  String aboutVersion(String version) => 'Version $version';
  @override
  String get aboutServiceProvider => 'Anbieter';
  @override
  String get aboutContact => 'Kontakt';
  @override
  String get aboutPrivacy => 'Datenschutz';
  @override
  String get aboutPrivacyText =>
      'CrispMath läuft vollständig auf dem Gerät. Keine Berechnung, kein '
      'Verlaufseintrag und keine benutzerdefinierte Variable wird je an '
      'einen Server übertragen. Die App erhebt keine Analysedaten und '
      'kontaktiert keine entfernten Dienste.';
  @override
  String get aboutDisclaimer => 'Haftungsausschluss';
  @override
  String get aboutDisclaimerText =>
      'CrispMath wird "wie besehen" bereitgestellt, ohne jegliche '
      'Gewährleistung. Die symbolische Engine kann bei schlecht '
      'konditionierten numerischen Eingaben oder nicht unterstützten '
      'symbolischen Ausdrücken ungenaue Ergebnisse liefern. Kritische '
      'Berechnungen unabhängig überprüfen.';
  @override
  String get aboutLicense => 'Lizenz';
  @override
  String get aboutLicenseText =>
      'CrispMath ist freie Software, veröffentlicht unter der GNU Affero '
      'General Public License Version 3 oder neuer, mit einer App-Store-'
      'Erlaubnis. Die mitgelieferten GMP-/MPFR-/MPC-/FLINT-Bibliotheken '
      'behalten ihre eigenen LGPL-Lizenzen; Quellcode-, Build- und Relink-'
      'Details stehen unter Open-Source-Lizenzen.';
  @override
  String get aboutOpenSourceLicenses => 'Open-Source-Lizenzen';
  @override
  String get settingsAbout => 'Über CrispMath';
  @override
  String get matrixDiagnosticsTitle => 'Matrix-Selbsttest';
  @override
  String get matrixDiagnosticsSubtitle =>
      'det / inv / transpose / + / * über die native Bridge prüfen.';
  @override
  String matrixDiagnosticsSummary(int passed, int total) =>
      '$passed von $total Prüfungen bestanden';
  @override
  String get unitConverterTitle => 'Einheitenumrechner';
  @override
  String get unitConverterSubtitle =>
      'Länge / Zeit / Masse / Temperatur / Geschwindigkeit / Winkel.';

  @override
  String get selectFunction => 'Funktion einfügen';

  @override
  String get dialogInsert => 'Einfügen';
  @override
  String get dialogClose => 'Schließen';
  @override
  String get dialogShowSteps => 'Schritte anzeigen';
  @override
  String get dialogVariable => 'Variable';
  @override
  String get dialogExpression => 'Ausdruck';
  @override
  String get dialogValue => 'Wert';
  @override
  String get dialogFunction => 'Funktion f(x)';

  @override
  String get integralTitle => 'Integral';
  @override
  String get nthRootTitle => 'n-te Wurzel';
  @override
  String get nthRootBase => 'Wert unter der Wurzel';
  @override
  String get limitTitle => 'Grenzwert';
  @override
  String get limitApproaches => 'strebt gegen';
  @override
  String get substituteTitle => 'Einsetzen';

  @override
  String get differentiationStepsTitle => 'Ableitungsschritte';
  @override
  String differentiationStepsHeader(String variable) =>
      'Ableiten nach $variable:';
  @override
  String get solveStepsTitle => 'Lösungsschritte';
  @override
  String get odeStepsTitle => 'Lösungsschritte der DGL';
  @override
  String get solveStepsEquationLabel => 'Gleichung oder Ausdruck';
  @override
  String get solveStepsSolveFor => 'Lösen nach';
  @override
  String get solveStepsHint => 'z. B. 2x + 3 = 7  oder  x^2 - 5x + 6';
  @override
  String solveStepsHeader(String variable) => 'Lösen nach $variable:';
  @override
  String get integrationStepsTitle => 'Integrationsschritte';
  @override
  String get integrationStepsIntegrandLabel => 'Integrand';
  @override
  String get integrationStepsWrt => 'Integrieren nach';
  @override
  String get integrationStepsHint => 'z. B. x^2  oder  sin(x) + 2x';
  @override
  String integrationStepsHeader(String variable) =>
      'Integrieren nach $variable:';

  @override
  String get errorSolveFormat =>
      'Fehler: solve()-Format ist solve(Gleichung, Variable)';
  @override
  String get errorInvalidSolve => 'Fehler: Ungültige solve()-Syntax';
  @override
  String get errorInvalidDiff => 'Fehler: Ungültige d/dx()-Syntax';
  @override
  String get errorInvalidFactor => 'Fehler: Ungültige factor()-Syntax';
  @override
  String get errorInvalidExpand => 'Fehler: Ungültige expand()-Syntax';
  @override
  String get errorInvalidSimplify => 'Fehler: Ungültige simplify()-Syntax';
  @override
  String get errorGcdArgs => 'Fehler: gcd() benötigt genau 2 Argumente';
  @override
  String get errorInvalidGcd => 'Fehler: Ungültige gcd()-Syntax';
  @override
  String get errorLcmArgs => 'Fehler: lcm() benötigt genau 2 Argumente';
  @override
  String get errorInvalidLcm => 'Fehler: Ungültige lcm()-Syntax';

  @override
  String get errorMissingAns => 'Kein Ans im Speicher.';
  @override
  String get errorParse =>
      'Der Ausdruck konnte nicht verstanden werden. Bitte auf unausgewogene Klammern, Tippfehler oder fehlende Operatoren prüfen.';
  @override
  String get errorUnbalancedParen =>
      'Hier steht eine schließende Klammer, zu der keine öffnende gehört.';
  @override
  String get errorDivisionByZero => 'Division durch null.';
  @override
  String errorUnknownFunction(String name) =>
      '\u0022$name\u0022 ist keine bekannte Funktion. Bitte die Schreibweise prüfen.';
  @override
  String errorUnitsDiffer(String a, String b) =>
      '$a und $b messen nicht dasselbe.';
  @override
  String errorCannotConvert(String from, String to) =>
      '$from lässt sich nicht in $to umrechnen.';
  @override
  String errorUsage(String signature) => 'Aufruf: $signature';
  @override
  String errorNeedsPlainNumber(String unit) =>
      'Hier wird eine reine Zahl gebraucht, nicht $unit.';
  @override
  String get errorOutsideDomain => 'Für dieses Argument gibt es kein Ergebnis.';
  @override
  String get errorIntegralDiverges => 'Dieses Integral hat keinen endlichen Wert: Es konvergiert nicht.';
  @override
  String get errorIntegralUndecided => 'Es ließ sich nicht entscheiden, ob dieses Integral einen endlichen Wert hat.';
  @override
  String get errorPartialFractions => 'Eine Partialbruchzerlegung braucht einen Bruch aus Polynomen, etwa 1/(x^2 - 1).';
  @override
  String errorStartingValue(String text) => 'Kein Anfangswert: $text. So geht es: y(0) = 1.';
  @override
  String errorStartingValuesMisfit(String solution) => 'Diese Anfangswerte passen nicht zur Lösung $solution.';
  @override
  String get errorCannotSolveOde => 'Für diese Differentialgleichung wurde keine Lösung gefunden.';
  @override
  String get errorNoRealSolution => 'Keine reelle Lösung gefunden.';
  @override
  String get errorNoAntiderivative =>
      'Keine Stammfunktion gefunden. Mit Grenzen lässt sich der Wert berechnen, etwa integrate(f, x, 0, 1).';
  @override
  String get errorCannotSolveInequality => 'Diese Ungleichung konnte nicht gelöst werden.';
  @override
  String get errorCannotSolve => 'Diese Gleichung konnte nicht gelöst werden.';
  @override
  String get errorCannotDifferentiate =>
      'Für diesen Ausdruck wurde keine Ableitung gefunden.';
  @override
  String errorComplexEigenvectors(String values) =>
      'Die Eigenvektoren sind komplex. Eigenwerte: $values';
  @override
  String logNotice(String works) =>
      'log ist jetzt der Logarithmus zur Basis 10, wie auf anderen Rechnern; ln ist der natürliche. Diese gespeicherten Inhalte verwenden log und können andere Ergebnisse liefern: $works';
  @override
  String get errorSumDiverges => 'Diese Summe hat keinen endlichen Wert.';
  @override
  String get errorNoSumFormula => 'Dafür ist keine Formel bekannt. Mit Zahlen als Grenzen geht es.';
  @override
  String get errorUndetermined => 'Das ließ sich für diese Funktion nicht bestimmen.';
  @override
  String get errorNoSuchPoint => 'Diese Funktion hat keinen solchen Punkt.';
  @override
  String get errorNoAsymptotes => 'Diese Funktion hat keine Asymptoten.';
  @override
  String get errorEndless => 'Es gibt unendlich viele Lösungen. Geben Sie beide Grenzen an, etwa zwischen 0 und 2pi.';
  @override
  String get errorNotPeriodic => 'Diese Funktion wiederholt sich nicht.';
  @override
  String get curveResultShape => 'Überblick';
  @override
  String get curveDomain => 'Definitionsbereich';
  @override
  String get curveRange => 'Wertebereich';
  @override
  String get curveSymmetry => 'Symmetrie';
  @override
  String get curveEven => 'Gerade: symmetrisch zur y-Achse';
  @override
  String get curveOdd => 'Ungerade: symmetrisch zum Ursprung';
  @override
  String get curvePeriod => 'Periode';
  @override
  String get curveAsymptotes => 'Asymptoten';
  @override
  String get errorInfiniteSum => 'Diese unendliche Summe konnte nicht berechnet werden.';
  @override
  String errorUnknownWords(String words) => 'Diese Wörter haben hier keine Bedeutung: $words';
  @override
  String errorNumbersSideBySide(String a, String b) => 'Zwischen $a und $b fehlt ein Rechenzeichen.';
  @override
  String errorSignsSideBySide(String a, String b) => 'Zwischen $a und $b fehlt eine Zahl.';
  @override
  String errorNothingAfter(String sign) => 'Nach $sign fehlt noch etwas.';
  @override
  String truth(bool value) => value ? 'wahr' : 'falsch';
  @override
  String didYouMean(String input) => 'War $input gemeint?';
  @override
  String currencyRateNote(String month) => 'Ungefährer Kurs, Stand $month';
  @override
  String get ratesUpdate => 'Kurse aktualisieren';
  @override
  String get ratesTitle => 'Wechselkurse';
  @override
  String ratesBuiltIn(String month) => '$month, mitgeliefert. Aktualisieren fragt frankfurter.dev nach den Kursen der Europäischen Zentralbank.';
  @override
  String ratesOfDay(String day) => 'Europäische Zentralbank, $day';
  @override
  String ratesUpdated(String day) => 'Neue Rechnungen verwenden die Kurse vom $day.';
  @override
  String get ratesFailed => 'Die Kurse konnten nicht aktualisiert werden. Die bisherigen gelten weiter.';
  @override
  String get errorManySolutions => 'Diese Gleichungen haben unendlich viele Lösungen.';
  @override
  String get errorCannotSolveSystem => 'Diese Gleichungen konnten nicht gelöst werden.';
  @override
  String get resultNoSolution => 'Keine Lösung';
  @override
  String get resultNoRealSolution => 'Keine reelle Lösung';
  @override
  String errorUnknownTarget(String name) =>
      'Unbekannte Einheit oder Darstellung: $name';
  @override
  String errorNumberAmbiguous(String number, String first, String second) =>
      '$number lässt sich auf zwei Arten lesen. Bitte $first oder $second schreiben.';
  @override
  String errorNotANumber(String number) =>
      '$number ist keine Zahl. Bitte Punkte und Kommas prüfen.';
  @override
  String get errorPlainNumber => 'eine reine Zahl';
  @override
  String errorWrongArity(String name) =>
      '\u0022$name\u0022 wurde mit der falschen Anzahl von Argumenten aufgerufen.';
  @override
  String get errorNativeRequired =>
      'Diese Operation benötigt die native Mathematik-Bibliothek, die auf dieser Plattform nicht geladen ist.';
  @override
  String get errorNativeRequiredWeb =>
      'Symbolische Mathematik (solve, factor, integrate, …) benötigt die Desktop- oder Mobil-App — im Browser nicht verfügbar.';
  @override
  String get webBannerCasLoading =>
      'Symbolische Engine im Browser wird geladen… solve, factor und integrate stehen gleich zur Verfügung.';
  @override
  String get webBannerCasPartial =>
      'Das vollständige symbolische CAS – einschließlich Hochpräzisions- und zahlentheoretischer Funktionen (isprime, factorint, evalf, Bessel) – läuft direkt hier im Browser. Nur die multivariate Faktorisierung benötigt weiterhin die Desktop- oder Mobil-App.';
  @override
  String get webBannerCasUnavailable =>
      'Browser-Version: symbolisches CAS, hochpräzise und zahlentheoretische Funktionen benötigen die Desktop- oder Mobil-App. Statistik, Matrizen, Sudoku/CSP, Einheiten und der Rechner funktionieren hier.';
  @override
  String get webDownloadApp => 'App holen';
  @override
  String get errorIntegrateNotImplemented =>
      'Symbolische Integration ist in diesem Build nicht verfügbar. Bitte ∫ mit Integrationsgrenzen verwenden für ein numerisches (bestimmtes) Ergebnis.';
  @override
  String get errorMatrixLiteral =>
      'Das Matrix-Literal ist fehlerhaft. Bitte Format [a,b; c,d] verwenden oder den Matrix-Editor öffnen.';
  @override
  String get errorInternalMatrixDisposed =>
      'Interne Matrix-Referenz ist nicht mehr gültig. Bitte die Operation erneut ausführen.';
  @override
  String errorInvalidSyntax(String op) =>
      'Die Argumente an $op() hatten nicht die erwartete Form. Bitte das Beispiel in Hilfe / Über prüfen.';

  @override
  String get exportDataTitle => 'Daten exportieren';
  @override
  String get exportDataSubtitle =>
      'Das JSON unten enthält alles, was CrispMath auf diesem Gerät gespeichert hat — Verlauf, Variablen, Funktionen, Parameter, Einstellungen. Vor einer Neuinstallation in eine Notiz oder Cloud-Datei kopieren.';
  @override
  String get exportDataCopy => 'In Zwischenablage kopieren';
  @override
  String get exportDataCopied => 'In Zwischenablage kopiert';
  @override
  String get historyEntryCopyResult => 'Ergebnis kopieren';
  @override
  String get historyEntryCopyLatex => 'Als LaTeX kopieren';
  @override
  String get historyEntryCopyLatexSubtitle =>
      'In Word/Notion/Markdown einfügen für gesetzte Mathematik';
  @override
  String get historyEntryReuse => 'Ausdruck wiederverwenden';
  @override
  String get historyEntryCopied => 'Kopiert';
  @override
  String get historyEntryInsertResult => 'Ergebnis einfügen';
  @override
  String get historyEntryInsertExpression => 'Ausdruck einfügen';
  @override
  String get historyEntryDelete => 'Löschen';
  @override
  String get historyEntryDeleted => 'Rechnung gelöscht';
  @override
  String get undo => 'Rückgängig';
  @override
  String get numberFormatAutomatic => 'Automatisch';
  @override
  String get numberFormatFixed => 'Feste Nachkommastellen';
  @override
  String get numberFormatScientific => 'Wissenschaftlich';
  @override
  String get numberFormatEngineering => 'Technisch';
  @override
  String settingsSignificantDigits(int n) => 'Geltende Ziffern: $n';
  @override
  String get settingsDigitGrouping => 'Zifferngruppen';
  @override
  String get settingsDecimalComma => 'Dezimalkomma';
  @override
  String get settingsSecondResult => 'Ergebnisse zusätzlich zeigen als';
  @override
  String get settingsSecondResultNone => 'Aus';

  // -- Round 91 --
  @override
  String get integralFrom => 'von';
  @override
  String get integralTo => 'bis';
  @override
  String get storeNameForm => 'Buchstaben, Ziffern und _, mit einem Buchstaben beginnend';
  @override
  String get storeAsFunctionLabel => 'Funktion';
  @override
  String get varViewerHint => 'Mit a = 5 speichern Sie einen Wert.';
  @override
  String storeReplaces(String old) => 'Ersetzt $old';
  @override
  String get storeAsVariable => 'Ergebnis als Variable speichern';
  @override
  String get storeAsFunction => 'Als Funktion speichern';
  @override
  String get storeVariableTitle => 'Als Variable speichern';
  @override
  String get storeFunctionTitle => 'Als Funktion speichern';
  @override
  String get storeNameLabel => 'Name';
  @override
  String get storeButton => 'Speichern';
  @override
  String storeSavedAs(String name) => 'Als $name gespeichert';

  // -- R91b --

  @override
  String get settingsExportData => 'Daten exportieren';
  @override
  String get settingsHelp => 'Hilfe & Funktionsreferenz';
  @override
  String get settingsHighContrast => 'Hoher Kontrast';
  @override
  String get settingsTextScale => 'Textgröße';

  @override
  String get settingsExactIntegerMode =>
      'Große ganze Zahlen mit allen Ziffern';
  @override
  String get settingsExactIntegerModeSubtitle =>
      '100! mit allen 158 Ziffern. Aus: gerundet, 9,33e157.';
  @override
  String get settingsAngleMode => 'Winkeleinheit';
  @override
  String get angleRadians => 'Bogenmaß';
  @override
  String get angleDegrees => 'Grad';
  @override
  String get angleGradians => 'Gon';
  @override
  String exactIntegerBadge(int digits) => 'Exakte Ganzzahl · $digits Ziffern';
  @override
  String get exactIntegerTapToCopy => 'Tippen zum Kopieren';

  @override
  String get calculating => 'Berechne …';

  @override
  String get moduleSudokuTitle => 'Sudoku-Löser';
  @override
  String get moduleSudokuSubtitle =>
      'Schritt für Schritt gelöst';
  @override
  String get sudokuSolveButton => 'Lösen';
  @override
  String get sudokuClearCell => 'Leeren';
  @override
  String get sudokuClearToStart => 'Rätsel zurücksetzen';
  @override
  String get sudokuSolvedCorrectly => 'Gelöst!';
  @override
  String get sudokuFilledWithErrors => 'Mit Fehlern';
  @override
  String get sudokuWinOverlayTapHint => 'Zum Schließen tippen';
  @override
  String get sudokuPresetLabelChooser => 'Rätsel';
  @override
  String get sudokuPresetCustom => 'Eigen';
  @override
  String sudokuPresetLabel(String id) {
    switch (id) {
      case 'small4x4Easy':
        return '4×4 leicht';
      case 'small4x4Medium':
        return '4×4 mittel';
      case 'small4x4Hard':
        return '4×4 schwer';
      case 'medium6x6':
        return '6×6 mittel';
      case 'eight8x8':
        return '8×8 mittel';
      case 'eight8x8X':
        return '8×8 Sudoku-X mittel';
      case 'eight8x8Disjoint':
        return '8×8 Disjunkt mittel';
      case 'eight8x8Killer':
        return '8×8 Killer';
      case 'ten10x10':
        return '10×10 mittel';
      case 'twelve12x12':
        return '12×12 mittel';
      case 'fifteen15x15':
        return '15×15 mittel';
      case 'standard9x9Easy':
        return '9×9 leicht';
      case 'standard9x9Medium':
        return '9×9 mittel';
      case 'standard9x9Hard':
        return '9×9 schwer (AI Escargot)';
      case 'standard9x9XEasy':
        return '9×9 Sudoku-X leicht';
      case 'killer4x4':
        return '4×4 Killer';
      case 'killer9x9':
        return '9×9 Killer';
    }
    return id;
  }

  @override
  String get sudokuVisualizerHeader => 'Such-Visualisierung';
  @override
  String get sudokuPlay => 'Start';
  @override
  String get sudokuPause => 'Pause';
  @override
  String get sudokuRestart => 'Neu';
  @override
  String get sudokuSpeedSlow => 'Langsam';
  @override
  String get sudokuSpeedMed => 'Mittel';
  @override
  String get sudokuSpeedFast => 'Schnell';
  @override
  String get sudokuGenerateButton => 'Erzeugen';
  @override
  String get sudokuGenerateSection => 'Neues Rätsel';
  @override
  String get sudokuDifficultyEasy => 'Leicht';
  @override
  String get sudokuDifficultyMedium => 'Mittel';
  @override
  String get sudokuDifficultyHard => 'Schwer';
  @override
  String get sudokuVariantRegular => 'Klassisch';
  @override
  String get sudokuVariantX => 'Sudoku-X';
  @override
  String get sudokuVariantKiller => 'Killer';
  @override
  String get sudokuVariantDisjoint => 'Disjunkt';
  @override
  String get sudokuCheckUnique => 'Eindeutigkeit prüfen';
  @override
  String get sudokuUniqueSolution => 'Eindeutige Lösung';
  @override
  String get sudokuMultipleSolutions => 'Mehrere Lösungen';
  @override
  String get sudokuShowHints => 'Hinweise anzeigen';
  @override
  String get sudokuShowHintsSubtitle =>
      'Bleistift-Notizen: für jedes leere Feld die Ziffern, die noch '
      'nicht durch Zeile, Spalte, Block oder Diagonale ausgeschlossen '
      'sind.';
  @override
  String get sudokuHintLevelOff => 'Aus';
  @override
  String get sudokuHintLevelBasic => 'Einfach';
  @override
  String get sudokuHintLevelAdvanced => 'Erweitert';
  @override
  String get sudokuHintLevelAdvancedHelp =>
      'Erweitert führt für jeden Kandidaten den vollständigen '
      'CSP-Solver aus und erkennt so auch versteckte Einzelne und '
      'nackte Paare. Langsamer — dauert bei schweren 9×9-Rätseln '
      'einige Sekunden.';
  @override
  String get sudokuHintLevelComputing =>
      'Erweiterte Hinweise werden berechnet…';

  @override
  String sudokuConstraintRow(int row) => 'Zeile $row';
  @override
  String sudokuConstraintCol(int col) => 'Spalte $col';
  @override
  String sudokuConstraintBox(int box) => 'Block $box';
  @override
  String sudokuConstraintCage(int cage, int sum) => 'Käfig $cage (Summe $sum)';
  @override
  String get sudokuConstraintMainDiagonal => 'Hauptdiagonale';
  @override
  String get sudokuConstraintAntiDiagonal => 'Antidiagonale';
  @override
  String sudokuConstraintDisjointGroup(int group) => 'Disjunkte Gruppe $group';
  @override
  String sudokuStepStart(int clues) =>
      'Start: $clues Vorgaben. Die Notizen zeigen, welche Ziffern jede '
      'leere Zelle noch annehmen kann: Eine Ziffer fällt weg, sobald eine '
      'Zelle derselben Zeile, Spalte oder Box sie schon enthält.';
  @override
  String sudokuStepNakedSingle(String cell, int value, int eliminated) =>
      'Nackter Single: $cell hat nur noch einen Kandidaten, also $value. '
      'Damit fällt $value in $eliminated Nachbarzellen weg.';
  @override
  String sudokuStepHiddenSingle(String unit, int value, String cell) =>
      'Versteckter Single: In $unit passt $value nur in $cell, auch wenn '
      '$cell noch andere Kandidaten hat.';
  @override
  String sudokuStepGuess(String cell, int value, String alternatives) =>
      'Kein Logikschritt greift mehr, also nimmt der Solver etwas an. '
      'Er wählt $cell, '
      'weil sie die wenigsten Kandidaten hat, probiert $value und merkt '
      'sich $alternatives fürs Backtracking.';
  @override
  String sudokuStepLastOption(String cell, int value) =>
      'Letzte Möglichkeit: Alle anderen Werte für $cell sind gescheitert, '
      'also $value (unter den früheren Annahmen).';
  @override
  String sudokuStepContradictionCell(String cell) =>
      'Widerspruch: $cell hat keinen Kandidaten mehr.';
  @override
  String sudokuStepContradictionUnit(String unit, int value) =>
      'Widerspruch: $value hat in $unit keinen Platz mehr.';
  @override
  String sudokuStepBacktrack(String cell) =>
      'Backtracking: alles seit der Annahme in $cell zurücknehmen und '
      'deren nächste Möglichkeit probieren.';
  @override
  String get sudokuStepSolved =>
      'Gelöst: Jede Zelle ist gefüllt und jede Regel erfüllt.';
  @override
  String sudokuExplainStats(
          int naked, int hidden, int guesses, int backtracks, int depth) =>
      [
        if (naked > 0) 'Nackte Singles $naked',
        if (hidden > 0) 'Versteckte Singles $hidden',
        if (guesses > 0) 'Annahmen $guesses',
        if (backtracks > 0) 'Backtracks $backtracks',
        if (depth > 0) 'Max. Tiefe $depth',
      ].join(' · ');
  @override
  String get sudokuExplainLogicOnly =>
      'Allein durch Logik gelöst: keine Annahme nötig.';
  @override
  String sudokuExplainTruncated(int shown) =>
      'Die ersten $shown Schritte werden gezeigt; die Lösung lief weiter.';
  @override
  String sudokuStepCage(int sum, int size, String combos, int removed) =>
      'Käfigsumme: $size Zellen müssen mit verschiedenen Ziffern $sum '
      'ergeben. Die möglichen Ziffernmengen sind $combos. Ihre gültigen '
      'Zuordnungen zu den Zellen zeigen, dass $removed Kandidaten in ihren '
      'jeweiligen Zellen nicht möglich sind; sie werden entfernt.';
  @override
  String sudokuStepLocked(int digit, String unit, String other, int removed) =>
      'Gesperrte Kandidaten: In $unit kann $digit nur in Zellen stehen, '
      'die auch zu $other gehören. Wo immer sie landet, hat $other dort '
      'seine $digit, daher fällt $digit aus $removed weiteren Zellen von '
      '$other.';
  @override
  String sudokuStepNakedSubset(
          int size, String cells, String digits, String unit, int removed) =>
      'Nacktes ${size == 2 ? 'Paar' : 'Tripel'}: $cells in $unit enthalten '
      'zusammen nur $digits, also gehören diese Ziffern in diese $size '
      'Zellen und fallen aus dem Rest von $unit ($removed Kandidaten).';
  @override
  String sudokuStepHiddenSubset(
          int size, String digits, String unit, String cells, int removed) =>
      'Verstecktes ${size == 2 ? 'Paar' : 'Tripel'}: In $unit passen '
      '$digits nur in $cells, also müssen diese Zellen sie aufnehmen und '
      'verlieren ihre übrigen Kandidaten ($removed entfernt).';
  @override
  String sudokuStepContradictionCage(int sum) =>
      'Widerspruch: Der Käfig mit Summe $sum kann seine Summe nicht mehr '
      'erreichen.';
  @override
  String sudokuExplainEliminations(
          int cages, int locked, int nakedSubsets, int hiddenSubsets) =>
      [
        if (cages > 0) 'Käfigsummen $cages',
        if (locked > 0) 'Gesperrte Kandidaten $locked',
        if (nakedSubsets > 0) 'Nackte Paare/Tripel $nakedSubsets',
        if (hiddenSubsets > 0) 'Versteckte Paare/Tripel $hiddenSubsets',
      ].join(' · ');
  @override
  String get sudokuSearchTreeTitle => 'Suchbaum';
  @override
  String get sudokuSearchTreeHint =>
      'Jeder Punkt ist eine Annahme, Kinder sind spätere Annahmen. Rote '
      'Punkte führten zu einem Widerspruch, grüne bilden den Weg zur '
      'Lösung. Der umrandete Punkt ist die Annahme im aktuellen Schritt.';
  @override
  String sudokuSearchTreeTruncated(int shown) =>
      'Die ersten $shown Annahmen werden gezeigt.';
  @override
  String get sudokuStepPrevious => 'Vorheriger Schritt';
  @override
  String get sudokuStepNext => 'Nächster Schritt';
  @override
  String get sudokuEnterClues =>
      'Vorgaben eingeben: Zelle antippen, dann Ziffer, um ein eigenes '
      'Rätsel zu analysieren.';
  @override
  String get sudokuConstraintStartingPosition => 'Ausgangsstellung';
  @override
  String sudokuError(SudokuError error) => switch (error.kind) {
        SudokuErrorKind.unsupported => 'Nicht unterstütztes Sudoku.',
        SudokuErrorKind.clashingClues =>
          'Die Vorgaben verletzen bereits eine Regel.',
        SudokuErrorKind.noSolution =>
          'Für dieses Sudoku gibt es keine Lösung.',
        SudokuErrorKind.placementLimit =>
          'Suche nach ${error.limit} Platzierungen abgebrochen.',
        SudokuErrorKind.cageWorkLimit =>
          'Suche beim Erreichen des Käfig-Arbeitslimits '
              '(${error.limit}) abgebrochen.',
      };

  @override
  String get moduleConstraintsTitle => 'Bedingungsprobleme';
  @override
  String get moduleConstraintsSubtitle =>
      'Ganzzahlige Gleichungen, Kryptarithmen';
  @override
  String get constraintsTabDiophantine => 'Diophantisch';
  @override
  String get constraintsTabCryptarithm => 'Kryptarithmus';
  @override
  String get constraintsTabDsl => 'Freitext';
  @override
  String get constraintsTabFlatZinc => 'FlatZinc';
  @override
  String get constraintsTabMagicSquare => 'Magisches Quadrat';
  @override
  String get constraintsMagicIntro =>
      'Erzeugt ein magisches Quadrat der gewählten Ordnung: die Zahlen '
      '1..N² so angeordnet, dass jede Zeile, jede Spalte und beide '
      'Diagonalen dieselbe Summe ergeben. Jedes „Erzeugen“ zeigt eine '
      'andere Ausrichtung einer Lösung.';
  @override
  String get constraintsMagicSize => 'Größe';
  @override
  String constraintsMagicConstant(int m) => 'Magische Konstante: $m';
  @override
  String constraintsSoftScore(int satisfied, int total) =>
      'Erfüllung: $satisfied / $total';
  @override
  String get constraintsMagicGenerate => 'Erzeugen';
  @override
  String get constraintsMagicHint =>
      'Jede Zeile, Spalte und Diagonale ergibt die magische Konstante.';
  @override
  String get constraintsDslIntro =>
      'Variablen deklarieren mit `vars: x, y in 1..9`, '
      'für Verschiedenheit `allDifferent(x, y, z)`, '
      'jede weitere Zeile ist eine Bedingung (z.B. `x + 2*y == 10`).';
  @override
  String get constraintsDslInputLabel => 'Bedingungsprogramm';
  @override
  String get constraintsDslExamplesButton => 'Beispiele';
  @override
  String get constraintsDslExamplesTooltip => 'Vorgefertigtes Beispiel laden';
  @override
  String constraintsDslExampleTitle(String id) {
    switch (id) {
      case 'magicSum':
        return '3-stellige magische Summe';
      case 'magicSquare3':
        return '3×3 magisches Quadrat';
      case 'magicSquare4':
        return '4×4 magisches Quadrat (Konstante 34)';
      case 'mapColoring':
        return 'Landkartenfärbung (K4)';
      case 'mapColoringAustralia':
        return 'Landkartenfärbung — Australien (3 Farben)';
      case 'mapColoringGermany':
        return 'Landkartenfärbung — Deutschland (braucht 4 Farben)';
      case 'orderedTriples':
        return 'Geordnete Tripel mit Summe 20';
      case 'equalSumSplit':
        return 'Gleichsummenteilung (Mengenpartition)';
      case 'coinChangeMin':
        return 'Wechselgeldproblem (Anzahl minimieren)';
      case 'knapsack':
        return '0/1-Rucksackproblem (Wert maximieren)';
      case 'productionPlanning':
        return 'Produktionsplanung (Gewinn maximieren)';
      case 'assignmentMinCost':
        return 'Zuordnungsproblem (Kosten minimieren)';
      case 'transportation':
        return 'Transportproblem (kostenminimaler Versand)';
      case 'schedulingMakespan':
        return 'Scheduling — Makespan minimieren';
      case 'cumulativeScheduling':
        return 'Kumulatives Scheduling — Kapazität 2';
      case 'rcpsp':
        return 'RCPSP — Crew + Ausrüstung';
      case 'logicGrid':
        return 'Logikrätsel — Deduktion';
      case 'nurseRostering':
        return 'Dienstplan (Schichtmuster)';
      case 'chromaticNumber':
        return 'Chromatische Zahl (wenigste Farben)';
      case 'menuPairing':
        return 'Menü-Kombinationen (Tabelle)';
      case 'packing':
        return '2D-Packung (diffN-Layout)';
      case 'deliveryRoute':
        return 'Lieferroute (circuit / TSP)';
      case 'shiftPrefs':
        return 'Schichtpräferenzen (soft / MaxCSP)';
      case 'committee':
        return 'Ausschusswahl (Mengenvariablen)';
    }
    return id;
  }

  @override
  String get constraintsFlatZincIntro =>
      'FlatZinc-Modell einfügen (typischerweise von mzn2fzn aus einer '
      'MiniZinc-Quelle erzeugt). Der Solver liefert die Standard-'
      'FlatZinc-Ausgabe: `name = wert;` pro `:: output_var`-Annotation, '
      'beendet mit `----------`, gefolgt von `==========` nach der '
      'letzten Lösung.';
  @override
  String get constraintsFlatZincInputLabel => 'FlatZinc-Quelltext';
  @override
  String get constraintsFlatZincAllSolutions => 'Alle Lösungen';
  @override
  String get constraintsFlatZincFirstSolution => 'Erste Lösung';
  @override
  String get constraintsFlatZincExhaustiveOne => '1 Lösung (vollständig)';
  @override
  String constraintsFlatZincExhaustiveN(int n) => '$n Lösungen (vollständig)';
  @override
  String get constraintsFlatZincUnsatisfiable => 'Unerfüllbar';
  @override
  String constraintsFlatZincExampleTitle(String id) {
    switch (id) {
      case 'nqueens4':
        return '4-Damen-Problem';
      case 'binPacking':
        return 'Bin-Packing (3 Objekte, 2 Behälter)';
    }
    return id;
  }

  @override
  String get constraintsExplainFailure => 'Konflikt erklären';
  @override
  String get constraintsExplainHeader => 'Minimaler Konflikt (QuickXplain)';
  @override
  String get constraintsExplainSatisfiable =>
      'Kein Konflikt — das Modell ist tatsächlich erfüllbar.';
  @override
  String constraintsExplainEntryCount(int n) => n == 1
      ? '1 widersprüchliche Bedingung'
      : '$n widersprüchliche Bedingungen';
  @override
  String constraintsExplainAltHeader(int n) =>
      'Ein weiterer minimaler Konflikt ($n Bedingungen)';
  @override
  String get constraintsExportFlatZinc => 'Als FlatZinc exportieren';
  @override
  String get constraintsVisualizeButton => 'Visualisieren';
  @override
  String get constraintsCompareStrategies => 'Strategien vergleichen';
  @override
  String get constraintsStrategyHeader => 'Suchstrategie-Vergleich';
  @override
  String get constraintsStrategyCol => 'Strategie';
  @override
  String get constraintsStrategyDecisions => 'Entscheidungen';
  @override
  String get constraintsStrategyBacktracks => 'Rücksprünge';
  @override
  String get constraintsStrategyPropagations => 'Propagationen';
  @override
  String get constraintsStrategyIterations => 'Iterationen';
  @override
  String get constraintsStrategyTime => 'Zeit';
  @override
  String get constraintsStructureButton => 'Struktur zeigen';
  @override
  String constraintsStructureHeader(int vars, int constraints) =>
      'Constraint-Netz · $vars Variablen · $constraints Constraints';
  @override
  String constraintsColorGraphHeader(int nodes, int colours) =>
      'Graphfärbung · $nodes Knoten · $colours Farben';
  @override
  String get constraintsTraceHeader => 'Propagierungs-Verlauf';
  @override
  String get constraintsTraceIntro =>
      'Schritt für Schritt durch den Löser: jede Entscheidung, jeder von '
      'einer Bedingung aus einem Wertebereich gestrichene Wert, jede '
      'Sackgasse und jedes Backtracking.';
  @override
  String constraintsTraceStepCounter(int current, int total) =>
      'Schritt $current / $total';
  @override
  String get constraintsTraceInitial =>
      'Anfangs-Wertebereiche — vor jeder Suche.';
  @override
  String constraintsTraceDecision(String variable, int value) =>
      'Entscheidung: versuche $variable = $value';
  @override
  String constraintsTracePrune(String values, String variable, String cause) =>
      'Streiche $values aus $variable — $cause';
  @override
  String constraintsTraceWipeout(String variable, String cause) =>
      'Sackgasse: Wertebereich von $variable geleert — $cause';
  @override
  String get constraintsTraceBacktrack =>
      'Backtracking — letzte Entscheidung zurücknehmen und einen anderen '
      'Wert versuchen.';
  @override
  String constraintsTraceBackjump(int from, int to) =>
      'Backjump von Tiefe $from zu Tiefe $to.';
  @override
  String get constraintsTraceSolutionStep => 'Lösung — alle Variablen belegt.';
  @override
  String constraintsTraceStats(
          int decisions, int prunes, int wipeouts, int backtracks) =>
      'Entscheidungen $decisions · Streichungen $prunes · Sackgassen '
      '$wipeouts · Backtracks $backtracks';
  @override
  String get constraintsTracePropagationOnly =>
      'Allein durch Propagation gelöst: keine Entscheidung nötig.';
  @override
  String get constraintsTraceTopConstraints =>
      'Bedingungen, die die meisten Werte gestrichen haben:';
  @override
  String constraintsTraceConstraintWork(
          int removed, int prunes, int wipeouts) =>
      '$removed Werte · $prunes Streichungen · $wipeouts Sackgassen';
  @override
  String get constraintsMagicVisualizeHint =>
      'Visualisieren zeigt, wie der Solver ein Quadrat aufbaut: welche '
      'Zelle er festlegt, was die Summen und die Alle-verschieden-Regel '
      'streichen und wo er zurückgeht. Für 3×3 und 4×4 verfügbar.';
  @override
  String get constraintsTraceSolved => 'Gelöst';
  @override
  String get constraintsTraceUnsat => 'Keine Lösung — Suchraum erschöpft';
  @override
  String constraintsTraceTruncatedNote(int n) =>
      'Verlauf bei $n Schritten gekappt — die Wiedergabe ist nur ein '
      'Anfangsausschnitt.';
  @override
  String get constraintsTraceObjectiveNote =>
      'Es wird die Zulässigkeitssuche gezeigt; die Zielfunktion wird '
      'ignoriert.';
  @override
  String get constraintsTracePlay => 'Abspielen';
  @override
  String get constraintsTracePause => 'Pause';
  @override
  String get constraintsTraceRestart => 'Neu starten';
  @override
  String get constraintsTraceStepBack => 'Schritt zurück';
  @override
  String get constraintsTraceStepForward => 'Schritt vor';
  @override
  String get constraintsExportedHeader => 'FlatZinc-Übersetzung';

  @override
  String get constraintsDiophantineIntro =>
      'Beschränkte ganzzahlige Variablen deklarieren, die zu '
      'erfüllenden Bedingungen auflisten — der Löser zählt alle '
      'ganzzahligen Lösungen auf (gedeckelt bei 100).';
  @override
  String get constraintsCryptarithmIntro =>
      'Ein Rätsel der Form `WORT1 + WORT2 = WORT3` eingeben (oder `−` '
      'statt `+`). Jeder Buchstabe ist eine Ziffer 0..9; führende '
      'Ziffern ungleich null; alle Buchstaben tragen verschiedene Ziffern.';
  @override
  String get constraintsVariablesLabel => 'Variablen';
  @override
  String get constraintsVariablesHint =>
      'Eine pro Zeile, Format: name in min..max';
  @override
  String get constraintsConstraintsLabel => 'Bedingungen';
  @override
  String get constraintsConstraintsHint =>
      'Eine pro Zeile. Vergleiche, Arithmetik, in/not-in Mengen alle '
      'unterstützt.';
  @override
  String get constraintsCryptarithmInputLabel => 'Rätsel';
  @override
  String get constraintsSolveButton => 'Lösen';
  @override
  String get constraintsCancelButton => 'Abbrechen';
  @override
  String get constraintsBadVarLine =>
      'Variablenzeile nicht erkannt. Erwartet: `name in min..max`';
  @override
  String get constraintsNoSolutions => 'Keine Lösungen.';
  @override
  String get constraintsCryptarithmFoundHeader => 'Ziffernzuordnung';
  @override
  String constraintsSolutionsHeader(int n) =>
      n == 1 ? '1 Lösung' : '$n Lösungen';
  @override
  String constraintsTruncatedHeader(int n) =>
      'Die ersten $n Lösungen (weitere existieren)';
  @override
  String get constraintsCopyResult => 'Lösungen kopieren';
  @override
  String get constraintsCopiedToast => 'In Zwischenablage kopiert.';
  @override
  String constraintsOptimalHeader(num objective) =>
      'Optimal: Zielfunktion = $objective';

  @override
  String get clearSearchTooltip => 'Suche leeren';

  @override
  String get helpModeEnableTooltip =>
      'Hilfemodus: jedes Bedienelement antippen für eine Erklärung';
  @override
  String get helpModeDisableTooltip => 'Hilfemodus beenden';
  @override
  String get keypadHelpLearnMore => 'Mehr erfahren';
  @override
  String get historyHelpTitle => 'So wurde dies berechnet';
  @override
  String historyHelpComputedVia(String engine) => 'Berechnet über $engine';
  @override
  String get historyHelpDirectEvaluation =>
      'Direkte numerische Auswertung — kein symbolischer Aufruf.';
  @override
  String get historyHelpShowSteps => 'Schritte anzeigen';

  @override
  String get moduleHelpTooltip => 'Was macht dieses Modul?';
  @override
  String moduleHelpTitle(ModuleHelpKind kind) {
    switch (kind) {
      case ModuleHelpKind.curveSketching:
        return 'Kurvendiskussion';
      case ModuleHelpKind.planes:
        return 'Ebenenanalyse';
      case ModuleHelpKind.conicSections:
        return 'Kegelschnitte';
      case ModuleHelpKind.triangle:
        return 'Dreieck';
      case ModuleHelpKind.statistics:
        return 'Statistik';
      case ModuleHelpKind.graphing3D:
        return '3D-Diagramme';
      case ModuleHelpKind.scene3D:
        return '3D-Szene';
      case ModuleHelpKind.constraints:
        return 'Bedingungen';
      case ModuleHelpKind.sudoku:
        return 'Sudoku';
      case ModuleHelpKind.notepad:
        return 'Notizblock';
    }
  }

  @override
  String moduleHelpDescription(ModuleHelpKind kind) {
    switch (kind) {
      case ModuleHelpKind.curveSketching:
        return 'Vollständige Analyse einer Funktion f(x) einer Variablen: '
            'Definitionsbereich, Nullstellen, Ableitung und kritische '
            'Punkte, Extrema, Wendepunkte, Asymptoten sowie eine Skizze.';
      case ModuleHelpKind.planes:
        return 'Analyse von 3D-Ebenen in Koordinatenform '
            '(ax + by + cz = d) oder Parameterform (Punkt + zwei '
            'Richtungsvektoren). Berechnet Normalenvektor, Achsen-'
            'schnittpunkte und paarweise Lagebeziehungen.';
      case ModuleHelpKind.conicSections:
        return 'Klassifiziert einen allgemeinen Kegelschnitt '
            'Ax² + Bxy + Cy² + Dx + Ey + F = 0 als Ellipse, Hyperbel, '
            'Parabel oder entartet und liefert Mittelpunkt, Achsen, '
            'Brennpunkte und Exzentrizität. Nutzt die Diskriminante '
            'B² − 4AC zur Klassifizierung.';
      case ModuleHelpKind.triangle:
        return 'Geben Sie drei der Seiten a, b, c und Winkel A, B, C ein, '
            'mindestens eine Seite. Die übrigen erscheinen in den leeren '
            'Feldern, dazu Zeichnung, Flächeninhalt, Höhen und Radien. '
            'Winkel sind in Grad und liegen der Seite mit ihrem Buchstaben '
            'gegenüber. Passen zwei Dreiecke, sind beide wählbar.';
      case ModuleHelpKind.statistics:
        return 'Deskriptive Statistik (Mittel, Median, Varianz, …), '
            'lineare Regression mit R² und Residuen, Normal- und '
            'Binomialverteilung mit PDF / CDF / Quantilen sowie '
            'Hypothesentests: Welch-t, gepaarter t-Test, einfache '
            'ANOVA, Chi-Quadrat-Anpassungs- und Unabhängigkeitstest, '
            'Fisher-Exakt, Wilcoxon-Vorzeichen-Rang und Vorzeichentest. '
            'Die Tests liefern Teststatistik, p-Wert und (falls '
            'anwendbar) ein Konfidenzintervall zum gewählten α.';
      case ModuleHelpKind.graphing3D:
        return 'Stellt z = f(x, y) als drehbares Drahtgitter dar. '
            'Ziehen zum Drehen; Pinch / Scrollen zum Zoomen. Die '
            'Resample-Aktion baut das Netz für die aktuelle Zoomstufe '
            'neu auf, sodass das Detail der Kameradistanz folgt.';
      case ModuleHelpKind.scene3D:
        return 'Mehrere 3D-Objekte gemeinsam darstellen — Ebenen, '
            'Geraden, Kugeln und Quadriken — in einer geteilten Szene. '
            'Hilfreich zur Visualisierung von Schnitten (etwa zweier '
            'Ebenen entlang einer Geraden) und zum schrittweisen Aufbau '
            'geometrischer Argumentationen.';
      case ModuleHelpKind.constraints:
        return 'Löst kombinatorische Probleme: diophantische '
            'Gleichungen (ganzzahlige Lösungen von ax + by = c), '
            'Kryptarithmen (SEND + MORE = MONEY-Stil), eine kleine '
            'DSL für endliche Bereichsbedingungen (`allDifferent`, '
            '`noOverlap`, `cumulative`, `minimize` / `maximize`) sowie '
            'einen FlatZinc-Tab für Probleme im MiniZinc-Zwischenformat.';
      case ModuleHelpKind.sudoku:
        return 'Löst 4×4- und 9×9-Rätsel einschließlich der Varianten '
            'X (Diagonale), Killer (Käfigsummen) und Disjoint-Groups. '
            'Der schrittweise Solver zeigt den Suchbaum, sodass '
            'nachvollziehbar wird, wie der Algorithmus die Kandidaten '
            'einschränkt. Tippstufen zeigen entweder die nächste '
            'Zellantwort oder eine logische Begründung dafür.';
      case ModuleHelpKind.notepad:
        return 'Jede Zeile wird beim Tippen berechnet, ihr Ergebnis steht rechts.\n'
            '`miete = 950 €` Ein Wert mit Namen für die Zeilen darunter\n'
            '`miete * 12` Rechnet mit, wenn sich der Wert ändert\n'
            '`Ans / 3` Das Ergebnis der Zeile darüber\n'
            '`summe` Addiert die Zeilen darüber bis zur Leerzeile\n'
            '`Essen: 48 € + 15%` Wörter vor einem Doppelpunkt sind eine Beschriftung\n'
            '`# Reise` Eine Überschrift, die das Folgende einklappt\n'
            '`12 * 3 // Notiz` Ein Kommentar\n'
            '`use Budget` Die Namen eines anderen Dokuments\n'
            '`fzn: …` Löst ein FlatZinc-Modell';
    }
  }

  @override
  String get workedExamplesTitle => 'Beispielaufgaben';
  @override
  String get workedExamplesSearchHint => 'Beispiele suchen…';
  @override
  String get workedExamplesEmpty => 'Keine Beispiele passen zum Filter.';
  @override
  String get workedExamplesCopy => 'Ausdruck kopieren';
  @override
  String get workedExamplesCopied =>
      'In Zwischenablage kopiert. Im Rechner einfügen zum Ausprobieren.';
  @override
  String get workedExamplesInsert => 'In Rechner einfügen';
  @override
  String get workedExamplesCatAll => 'Alle';
  @override
  String get workedExamplesCatCalculus => 'Analysis';
  @override
  String get workedExamplesCatAlgebra => 'Algebra';
  @override
  String get workedExamplesCatLinearAlgebra => 'Lineare Algebra';
  @override
  String get workedExamplesCatNumberTheory => 'Zahlentheorie';
  @override
  String get workedExamplesCatStatistics => 'Statistik';
  @override
  String get workedExamplesCatUnits => 'Einheiten';
  @override
  String get workedExamplesCatConstraints => 'Bedingungen';
  @override
  String? workedExampleTitle(String id) {
    switch (id) {
      case 'dsolveSecondOrder':
        return 'Lineare DGL zweiter Ordnung';
      case 'dsolveSeparable':
        return 'Trennbare DGL erster Ordnung';
      case 'taylorSine':
        return 'Taylor-Reihe des Sinus';
      case 'rationalLogIntegral':
        return 'Logarithmisches Integral (Rothstein–Trager)';
      case 'quadraticInequality':
        return 'Quadratische Ungleichung';
      case 'piecewiseSelect':
        return 'Abschnittsweise Auswahl';
      case 'linsolveSystem':
        return 'Lineares Gleichungssystem lösen';
      case 'killerSudoku':
        return 'Killer-Sudoku (9×9)';
      case 'constraintEditor':
        return 'Freitext-Bedingungseditor';
      case 'dslMagicSquare':
        return '3×3 magisches Quadrat (DSL)';
      case 'dslMapColoring':
        return 'Landkartenfärbung K4 (DSL)';
      case 'dslOrderedTriples':
        return 'Geordnete Tripel mit Summe 20 (DSL)';
      case 'dslMapColoringAustralia':
        return 'Landkartenfärbung — Australien, 3 Farben (DSL)';
      case 'dslMapColoringGermany':
        return 'Landkartenfärbung — Deutschland, braucht 4 Farben (DSL)';
      case 'dslKnapsack':
        return '0/1-Rucksackproblem — Wert maximieren (DSL)';
      case 'dslTransportation':
        return 'Transportproblem — kostenminimaler Versand (DSL)';
      case 'dslCoinChange':
        return 'Wechselgeldproblem — Anzahl minimieren (DSL)';
      case 'dslSchedulingMakespan':
        return 'Einzelmaschinen-Scheduling — Makespan minimieren (DSL)';
      case 'dslCumulativeScheduling':
        return 'Parallele Ressourcen-Planung — cumulative (DSL)';
      case 'dslRcpsp':
        return 'Projektplanung RCPSP — zwei Ressourcen (DSL)';
      case 'cryptSendMoreMoney':
        return 'Kryptarithmus — SEND + MORE = MONEY';
      case 'derivPoly':
        return 'Ableitung eines Polynoms';
      case 'chainRule':
        return 'Beispiel zur Kettenregel';
      case 'integralByParts':
        return 'Unbestimmtes Integral mit partieller Integration';
      case 'definiteIntegral':
        return 'Bestimmtes Integral';
      case 'sinxOverX':
        return 'Grenzwert an einer behebbaren Singularität';
      case 'partialFractions':
        return 'Partialbruchzerlegung';
      case 'quadraticFormula':
        return 'Mitternachtsformel';
      case 'factorCubic':
        return 'Polynom faktorisieren';
      case 'expandBinomial':
        return 'Binom ausmultiplizieren';
      case 'simplifyRational':
        return 'Rationalen Ausdruck vereinfachen';
      case 'polyGcdShared':
        return 'Polynom-ggT';
      case 'polyDiscriminantCubic':
        return 'Polynom-Diskriminante';
      case 'polyFactorMod':
        return 'Faktorisierung modulo p';
      case 'matrixDet':
        return 'Determinante einer Matrix';
      case 'matrixInverse':
        return 'Inverse einer Matrix';
      case 'rref':
        return 'Reduzierte Zeilenstufenform';
      case 'factorial100':
        return 'Fakultät — exakte Ganzzahl';
      case 'fibonacci50':
        return 'Fibonacci-Zahl';
      case 'gcdEuclid':
        return 'ggT mit Euklid';
      case 'isprime':
        return 'Primzahltest (kleines n)';
      case 'piPrecision':
        return 'π auf 100 Stellen';
      case 'ePrecision':
        return 'e auf 50 Stellen';
      case 'factorint360':
        return 'Primfaktorzerlegung';
      case 'nextprime1000':
        return 'Nächste Primzahl nach 1000';
      case 'mersenneM31':
        return 'Mersenne-Primzahl M31';
      case 'divisors12':
        return 'Alle Teiler';
      case 'eulerTotient':
        return 'Eulersche φ-Funktion';
      case 'modpowCrypto':
        return 'Modulare Exponentiation';
      case 'contFracPi':
        return 'Kettenbruch von π';
      case 'zetaBasel':
        return 'Riemannsche Zeta — das Basler Problem';
      case 'gammaHalf':
        return 'Gamma an einer halbzahligen Stelle';
      case 'evalfLn10':
        return 'Arbiträr-präzises evalf';
      case 'besselJZero':
        return 'Besselfunktion';
      case 'cevalfPow':
        return 'Komplexe Hochpräzision';
      case 'booleanIsprimeAnd':
        return 'Primzahl und beschränkt';
      case 'booleanEqualityFold':
        return 'Gleichheits-Auswertung';
      case 'booleanNotPrime':
        return 'Negation';
      case 'booleanOrChain':
        return 'Disjunktion über Vergleiche';
      case 'booleanIfFold':
        return 'Bedingte Auswertung';
      case 'compoundInterest':
        return 'Zinseszins';
      case 'zScore':
        return 'Z-Wert nachschlagen';
      case 'statsHypothesisTests':
        return 'Hypothesentests-Bereich';
      case 'statsWelchTwoSample':
        return 'Welch-Zweistichproben-t (vorbefüllt)';
      case 'statsAnovaThreeGroups':
        return 'Einfaktorielle ANOVA (vorbefüllt)';
      case 'statsChiSquareGof':
        return 'Chi-Quadrat-Anpassungstest (vorbefüllt)';
      case 'unitConversion':
        return 'Einheitenumrechnung inline';
      case 'compositeDim':
        return 'Arithmetik mit zusammengesetzten Dimensionen';
    }
    return additionalWorkedExampleTitle('de', id);
  }

  @override
  String? workedExampleDescription(String id) {
    switch (id) {
      case 'dsolveSecondOrder':
        return 'y\'\' + 3y\' + 2y = 0 über die charakteristischen Wurzeln −1, −2.';
      case 'dsolveSeparable':
        return 'y\' = x·y trennt sich zu ∫dy/y = ∫x dx → C·e^(x²/2).';
      case 'taylorSine':
        return 'sin(x) um 0 bis 7 Terme — ungerade Potenzen, (−1)^k/(2k+1)!.';
      case 'rationalLogIntegral':
        return '∫ (3x² + 1)/(x³ + x + 1) dx = log(x³ + x + 1) — der Zähler ist die Ableitung des Nenners.';
      case 'quadraticInequality':
        return 'x² − 4 > 0 lösen → x < −2 ∨ x > 2 (Vorzeichenanalyse zwischen den Nullstellen).';
      case 'piecewiseSelect':
        return 'piecewise(Bedingung, Wert, …) wählt den ersten wahren Zweig — Grundlage abschnittsweiser benutzerdefinierter Funktionen.';
      case 'linsolveSystem':
        return 'x + y = 3, x − y = 1 → x = 2, y = 1 (exaktes symbolisches linsolve).';
      case 'killerSudoku':
        return 'Öffnet das Sudoku-Modul mit dem 9×9-Killer-Voreinstellung.';
      case 'constraintEditor':
        return 'Öffnet das Bedingungsmodul — Variablen deklarieren, Bedingungen hinzufügen, lösen.';
      case 'dslMagicSquare':
        return 'Lädt das 9-Variablen-Programm für das magische Quadrat in den DSL-Editor.';
      case 'dslMapColoring':
        return 'Lädt eine K4-Graphfärbung mit 3 Farben — bewusst unlösbar, um den "keine Lösungen"-Pfad zu zeigen.';
      case 'dslOrderedTriples':
        return 'Lädt ein DSL-Programm, das (a, b, c) mit a < b < c und a + b + c = 20 aufzählt.';
      case 'dslMapColoringAustralia':
        return 'Lädt die 7-Regionen-Australienkarte (Russell & Norvig). Drei Farben genügen; die Lösung wird als farbige Karte dargestellt.';
      case 'dslMapColoringGermany':
        return 'Lädt die 16 Bundesländer. Anders als Australien braucht diese Karte vier Farben (ein 5-Rad um Thüringen) — ändere den Wertebereich auf 1..3, um sie unlösbar zu machen.';
      case 'dslKnapsack':
        return 'Lädt ein 0/1-Rucksackproblem mit vier Gegenständen unter Gewichtsschranke; `maximize` liefert die wertoptimale Auswahl.';
      case 'dslTransportation':
        return 'Lädt ein ausgeglichenes Transportproblem (2 Lager → 3 Kunden, Angebot = Nachfrage); `minimize` liefert den kostenminimalen Versandplan.';
      case 'dslCoinChange':
        return 'Lädt ein DSL-Programm, das 17¢ mit den wenigsten Münzen aus {1, 5, 10, 25} via `minimize` zahlt.';
      case 'dslSchedulingMakespan':
        return 'Lädt ein DSL-Programm, das drei Aufgaben (Dauern 4/3/2) auf einer Maschine via `noOverlap` plant und den Makespan minimiert.';
      case 'dslCumulativeScheduling':
        return 'Lädt ein DSL-Programm, das drei Aufgaben auf einer Ressource der Kapazität 2 via `cumulative` plant und den Makespan minimiert.';
      case 'dslRcpsp':
        return 'Lädt ein DSL-Programm mit zwei parallelen `cumulative`-Auflagen (Crew + Ausrüstung, je Kapazität 3) über vier Aufgaben; minimiert den Makespan.';
      case 'cryptSendMoreMoney':
        return 'Öffnet den Kryptarithmus-Tab mit dem klassischen Rätsel: jeder Buchstabe ist eine andere Ziffer 0–9 (keine führenden Nullen). Eindeutige Lösung 9567 + 1085 = 10652.';
      case 'derivPoly':
        return 'd/dx von x³ − 4x + 7 an beliebigem x.';
      case 'chainRule':
        return 'd/dx von sin(x²) — Kettenregel auf das innere x².';
      case 'integralByParts':
        return '∫ x·sin(x) dx — wähle u = x, dv = sin(x) dx.';
      case 'definiteIntegral':
        return '∫₀¹ x² dx = 1/3 nach dem Hauptsatz.';
      case 'sinxOverX':
        return 'lim x→0 sin(x)/x = 1 (der Klassiker).';
      case 'partialFractions':
        return '∫ 1/(x² − 1) dx mit Cover-up an x = ±1.';
      case 'quadraticFormula':
        return 'Löse 2x² + 5x − 3 = 0 über die Diskriminante.';
      case 'factorCubic':
        return 'Faktorisiere x³ − 8 — Summen-/Differenzformel.';
      case 'expandBinomial':
        return '(x + 2)⁵ ausmultiplizieren — Pascalsches Dreieck.';
      case 'simplifyRational':
        return '(x² − 4)/(x − 2) auf einfachste Form kürzen.';
      case 'polyGcdShared':
        return 'polygcd(x² − 1, x² − 2x + 1) — der gemeinsame Faktor x − 1.';
      case 'polyDiscriminantCubic':
        return 'polydiscriminant(x³ − 2) — ungleich null ⇒ verschiedene '
            'Nullstellen.';
      case 'polyFactorMod':
        return 'polyfactor(x⁴ + 1, mod=2) — über ℚ irreduzibel, '
            '(x + 1)⁴ über 𝔽₂.';
      case 'matrixDet':
        return 'det einer 3×3 — Laplace-Entwicklung oder Zeilen­reduktion.';
      case 'matrixInverse':
        return 'Inverse einer 2×2 — A⁻¹ = adj(A)/det(A).';
      case 'rref':
        return 'rref einer 2×3-erweiterten Systemmatrix.';
      case 'factorial100':
        return '100! — 158 Ziffern, im Exakt-Ganzzahl-Modus erhalten.';
      case 'fibonacci50':
        return 'fib(50) — Rekursion bis zu einem großen Glied.';
      case 'gcdEuclid':
        return 'gcd(252, 105) — die ursprüngliche Rekursion.';
      case 'isprime':
        return 'isprime(2027) — schnelle Probedivision.';
      case 'piPrecision':
        return 'pi(100) — hochpräzise Konstante über MPFR.';
      case 'ePrecision':
        return 'e(50) — gleiche MPFR-Pipeline wie pi(N).';
      case 'factorint360':
        return 'factorint(360) → 2³ · 3² · 5 mit Unicode-Hochzahlen.';
      case 'nextprime1000':
        return 'nextprime(1000) — FLINT-gestützt über SymEngine ntheory.';
      case 'mersenneM31':
        return 'factorint(2^31 − 1) — bestätigt die achte Mersenne-Primzahl '
            'als einzelnen Faktor.';
      case 'divisors12':
        return 'divisors(12) → 1, 2, 3, 4, 6, 12 — aus der '
            'Primfaktorzerlegung abgeleitet.';
      case 'eulerTotient':
        return 'totient(36) — Anzahl der zu 36 teilerfremden Reste.';
      case 'modpowCrypto':
        return 'modpow(2, 100, 1000000007) — Kern von RSA / Diffie-Hellman.';
      case 'contFracPi':
        return 'cfrac(pi, 10) — die Entwicklung [3; 7, 15, 1, 292, …] '
            'hinter 355/113.';
      case 'zetaBasel':
        return 'zeta(2) — Eulers ζ(2) = π²/6 ≈ 1,6449.';
      case 'gammaHalf':
        return 'gamma(0.5) — Γ(½) = √π ≈ 1,7725.';
      case 'evalfLn10':
        return 'evalf(ln(10), 50) — beliebiger Ausdruck auf 50 Stellen.';
      case 'besselJZero':
        return 'besselj(0, 1) — J₀(1) ≈ 0,7652, über MPFR. Zeichne '
            'besselj(0, x).';
      case 'cevalfPow':
        return 'cevalf((1+I)^10, 20) — (1+i)¹⁰ = 32i, über MPC.';
      case 'booleanIsprimeAnd':
        return 'isprime(17) und 17 < 20 — beide Teile wahr, also ist die '
            'Konjunktion wahr.';
      case 'booleanEqualityFold':
        return '2 == 2 — konstante Operanden werden zu „wahr" reduziert.';
      case 'booleanNotPrime':
        return 'not isprime(15) — 15 = 3·5, also ergibt die Verneinung wahr.';
      case 'booleanOrChain':
        return '(5 > 3) oder (1 == 2) — der erste Teil ist wahr, deshalb ist '
            'die gesamte Disjunktion wahr.';
      case 'booleanIfFold':
        return 'if(isprime(7), 100, 200) — die Bedingung wird zu „wahr" '
            'ausgewertet, also gewinnt der Then-Zweig.';
      case 'compoundInterest':
        return '1000 € zu 5 % über 10 Jahre, jährliche Verzinsung.';
      case 'zScore':
        return 'Zum Statistik-Reiter → Verteilungen wechseln, um Φ(1,96) '
            '≈ 0,975 zu berechnen.';
      case 'statsHypothesisTests':
        return 'Öffnet das Statistik-Modul direkt auf dem Tests-Reiter — '
            'Einstichproben-t, Zweistichproben-t (Welch), gepaart, ANOVA, '
            'Chi-Quadrat und Wilcoxon — mit vorbefüllten Beispieldaten.';
      case 'statsWelchTwoSample':
        return 'Öffnet den Tests-Reiter beim Welch-Zweistichproben-t mit '
            'zwei bereits eingetragenen Gruppen ungleicher Varianz.';
      case 'statsAnovaThreeGroups':
        return 'Öffnet den Tests-Reiter bei der einfaktoriellen ANOVA mit '
            'drei bereits eingetragenen, getrennten Gruppen.';
      case 'statsChiSquareGof':
        return 'Öffnet den Tests-Reiter beim Chi-Quadrat-Anpassungstest mit '
            'bereits eingetragenen beobachteten Häufigkeiten gegen eine '
            'Gleichverteilung.';
      case 'unitConversion':
        return '100 km/h in mph umgerechnet — V2 inline-Parser.';
      case 'compositeDim':
        return '100 m / 10 s ergibt eine Geschwindigkeit in m/s — V5-Parser.';
    }
    return additionalWorkedExampleDescription('de', id);
  }

  // Round 100: DE function-reference prose. CAS category translated
  // as the pilot; other categories return null and fall back to the
  // English catalog until translated.
  @override
  String? functionRefDescription(String id) {
    switch (id) {
      case 'solve':
        return 'Löst eine Gleichung symbolisch nach einer Variablen auf; '
            'gibt eine Liste von Lösungen zurück.';
      case 'expand':
        return 'Multipliziert Produkte und Potenzen zu einer Summe von '
            'Monomen aus.';
      case 'simplify':
        return 'Fasst gleichartige Terme zusammen, kürzt gemeinsame Faktoren '
            'und wendet algebraische Standardidentitäten an.';
      case 'factor':
        return 'Faktorisiert ein Polynom über den rationalen Zahlen in '
            'irreduzible Faktoren.';
      case 'diff':
        return 'Symbolische erste Ableitung nach einer Variablen.';
      case 'integrate':
        return 'Unbestimmtes Integral (3 Argumente) oder bestimmtes Integral '
            '(5 Argumente) mit numerischem Rückfall.';
      case 'subst':
        return 'Ersetzt jedes freie Vorkommen von `variable` in `expression` '
            'durch `value`. Auch als `substitute(...)` verfügbar.';
      case 'limit':
        return 'Numerischer Grenzwert, wenn `variable` gegen `point` strebt. '
            '`point` kann ein endlicher Wert oder `oo` / `-oo` sein.';
      case 'gcd':
        return 'Größter gemeinsamer Teiler zweier ganzer Zahlen oder Polynome.';
      case 'lcm':
        return 'Kleinstes gemeinsames Vielfaches zweier ganzer Zahlen oder '
            'Polynome.';
      case 'polygcd':
        return 'Normierter größter gemeinsamer Teiler zweier univariater '
            'Polynome über ℚ.';
      case 'polydiv':
        return 'Polynomdivision von `p ÷ q` über ℚ. Gibt Quotient und '
            'Rest zurück.';
      case 'polyresultant':
        return 'Resultante Res(p, q) — genau dann null, wenn `p` und `q` '
            'einen nichtkonstanten gemeinsamen Faktor haben.';
      case 'polydiscriminant':
        return 'Diskriminante eines univariaten Polynoms (Grad ≥ 1) — genau '
            'dann null, wenn `p` eine mehrfache Nullstelle besitzt.';
      case 'polyfactor':
        return 'Faktorisiert ein univariates Polynom über dem endlichen '
            'Körper 𝔽ₖ (k prim) in normierte irreduzible Faktoren. Für die '
            'Faktorisierung über ℚ dient `factor`.';
      case 'gamma':
        return 'Die Gammafunktion Γ(x) — die stetige Fortsetzung von '
            '(x − 1)! auf die reellen und komplexen Zahlen.';
      case 'zeta':
        return 'Die Riemannsche Zetafunktion ζ(s) = Σ 1/nˢ und ihre '
            'analytische Fortsetzung.';
      case 'erf':
        return 'Die Fehlerfunktion erf(x) = (2/√π) ∫₀ˣ e^(−t²) dt — zentral '
            'für die Normalverteilung.';
      case 'lambertw':
        return 'Die Lambertsche W-Funktion — die Umkehrfunktion von x·eˣ, '
            'sodass W(x)·e^(W(x)) = x.';
      case 'beta':
        return 'Die Betafunktion B(a, b) = Γ(a)·Γ(b) / Γ(a + b).';
      case 'besselj':
        return 'Besselfunktion erster Art Jₙ(x) — ganzzahlige Ordnung n, '
            'reelles x. Grafikfähig.';
      case 'bessely':
        return 'Besselfunktion zweiter Art Yₙ(x) (Weber-Funktion) — '
            'ganzzahlige Ordnung n, reelles x > 0. Grafikfähig.';
      case 'factorial':
        return 'Exakte ganzzahlige Fakultät. Kleine `n` nutzen Darts '
            '`BigInt`; große `n` werden an SymEngine übergeben.';
      case 'fibonacci':
        return 'n-te Fibonacci-Zahl. `fib(n)` ist der Kurzname.';
      case 'taylor':
        return 'Taylor-/Maclaurin-Polynom von f am Entwicklungspunkt x0 '
            '(Standard 0), abgeschnitten nach n Termen (Standard 6). '
            'SymEngine-Reihe (FLINT-gestützt); nativ und im Web verfügbar.';
      case 'linsolve':
        return 'Löst ein Gleichungssystem. Einfach "x + y = 3, x - y = 1" '
            'eingeben, oder die Unbekannten nach den mit ";" getrennten '
            'Gleichungen nennen. Nativ und im Web verfügbar.';
      case 'extrema':
        return 'Die höchsten und tiefsten Punkte einer Kurve in ihrer Umgebung.';
      case 'inflection':
        return 'Wo eine Kurve die Seite wechselt, nach der sie sich krümmt.';
      case 'domain':
        return 'Die Zahlen, für die ein Ausdruck einen Wert hat.';
      case 'tangent':
        return 'Die Gerade, die eine Kurve in einem Punkt berührt.';
      case 'valuerange':
        return 'Die Höhen, die eine Kurve erreicht.';
      case 'asymptotes':
        return 'Die Geraden, denen eine Kurve immer näher kommt.';
      case 'period':
        return 'Der kürzeste Abstand, nach dem sich eine Kurve wiederholt.';
      case 'symmetry':
        return 'Ob eine Funktion gerade, ungerade oder keines von beiden ist.';
      case 'areabetween':
        return 'Die Fläche zwischen zwei Kurven, zwischen ihren Schnittpunkten oder von a bis b.';
      case 'arclength':
        return 'Die Länge einer Kurve zwischen zwei Stellen.';
      case 'implicitdiff':
        return 'Die Steigung dy/dx einer Kurve, die eine Gleichung in x und y beschreibt.';
      case 'gradient':
        return 'Die Ableitungen einer Funktion nach jeder ihrer Variablen.';
      case 'solvewithin':
        return 'Die Lösungen einer Gleichung zwischen zwei Grenzen.';
      case 'apart':
        return 'Schreibt einen Bruch aus Polynomen als Summe von Partialbrüchen.';
      case 'dsolve':
        return 'Löst eine DGL exakt. Zweiter Ordnung: linear mit konstanten '
            'Koeffizienten (homogen + Ansatz vom Typ der rechten Seite). '
            'Erster Ordnung: trennbar, linear (integrierender Faktor), '
            'Bernoulli und exakt (M dx + N dy = 0 mit dem impliziten '
            'Potenzial F(x, y) = C1).';
      // --- Zahlentheorie ---
      case 'isprime':
        return 'Probabilistischer Primzahltest für ganze Zahlen.';
      case 'nextprime':
        return 'Kleinste Primzahl, die echt größer als `n` ist.';
      case 'prevprime':
        return 'Größte Primzahl, die echt kleiner als `n` ist. Fehler, wenn '
            'keine solche Primzahl existiert (z. B. `prevprime(2)`).';
      case 'factorint':
        return 'Primfaktorzerlegung als `p₁^e₁ · p₂^e₂ · …` mit hochgestellten '
            'Unicode-Exponenten.';
      case 'divisors':
        return 'Alle positiven Teiler von `n`, aufsteigend sortiert und durch '
            'Komma getrennt.';
      case 'totient':
        return 'Eulersche φ-Funktion φ(n): Anzahl der zu `n` teilerfremden '
            'Zahlen in 1..n.';
      case 'modpow':
        return 'Modulare Exponentiation `aᵉ mod m`. Ein negativer Exponent '
            'nutzt das modulare Inverse von `a` (sofern es existiert).';
      case 'modinv':
        return 'Modulares Inverses `a⁻¹ mod m` über den erweiterten '
            'euklidischen Algorithmus. Fehler, wenn `ggT(a, m) ≠ 1`.';
      case 'jacobi':
        return 'Jacobi-Symbol (a/n) ∈ {−1, 0, 1} für ungerades positives `n`; '
            'verallgemeinert das Legendre-Symbol.';
      case 'cfrac':
        return 'Kettenbruchentwicklung `[a₀; a₁, …]` von `x` mit `n` Gliedern. '
            '`x` kann `pi` / `e` / `EulerGamma` / `sqrt(2)`, eine rationale '
            'Zahl `p/q` oder eine Dezimalzahl sein.';
      case 'convergent':
        return 'Der k-te Näherungsbruch `p/q` des Kettenbruchs von `x` — eine '
            'beste rationale Näherung für seine Nennergröße.';
      // --- Hochpräzision ---
      case 'pi_precision':
        return 'π auf N Dezimalstellen über MPFR; gibt die reine Ziffernfolge '
            'zurück.';
      case 'e_precision':
        return 'Eulersche Zahl e auf N Dezimalstellen über MPFR.';
      case 'sqrt_precision':
        return 'Quadratwurzel der ganzen Zahl `k` auf N Dezimalstellen über '
            'MPFR. Die zweiargumentige Form wählt den Hochpräzisionspfad.';
      case 'eulergamma_precision':
        return 'Euler-Mascheroni-Konstante γ ≈ 0,5772… auf N Dezimalstellen '
            'über MPFR.';
      case 'evalf':
        return 'Wertet einen beliebigen reellen Ausdruck auf N Dezimalstellen '
            'über MPFR aus — der arbiträr-präzise Zahlenwert von `expr`.';
      // --- Matrizen / Lineare Algebra ---
      case 'cevalf':
        return 'Komplexe arbiträr-präzise Auswertung — wie `evalf`, behält '
            'aber den Imaginärteil und gibt `a + b·I` auf N Stellen über '
            'MPC zurück.';
      case 'matrix_literal':
        return 'Matrix-Literal: eine Liste von Zeilen, jede Zeile eine Liste '
            'von Zellausdrücken. Zellen können Zahlen, Brüche oder symbolisch '
            'sein.';
      case 'det':
        return 'Determinante einer quadratischen Matrix. Gibt einen '
            'symbolischen Skalar zurück.';
      case 'inv':
        return 'Inverse einer quadratischen, regulären Matrix. Fehler, wenn '
            '`det = 0`.';
      case 'transpose':
        return 'Transponierte: Vertauschen von Zeilen und Spalten. '
            'Funktioniert auch für rechteckige Matrizen.';
      case 'rref':
        return 'Reduzierte Zeilenstufenform über den Gauß-Jordan-Algorithmus. '
            'Funktioniert über symbolische/rationale Einträge.';
      case 'matrix_arithmetic':
        return 'Elementweise Addition/Subtraktion und Matrizenmultiplikation '
            'auf `Matrix(...)`-Literalen.';
      case 'eigenvalues':
        return 'Eigenwerte einer quadratischen numerischen Matrix über den '
            'QR-Algorithmus. Gibt auch komplexe Eigenwerte zurück.';
      case 'eigenvectors':
        return 'Jeder Eigenwert einer quadratischen numerischen Matrix mit '
            'seinem Eigenvektor. Nur für reelle Eigenwerte.';
      // --- Statistik ---
      case 'mean':
        return 'Arithmetisches Mittel einer Stichprobe als Zahlenliste. Im '
            'Reiter „Deskriptive Statistik" des Statistik-Moduls zusammen mit '
            'den üblichen Kennzahlen verfügbar.';
      case 'one_sample_t':
        return 'Einstichproben-t-Test: Weicht das Stichprobenmittel von einem '
            'angenommenen Populationsmittel μ₀ ab? Gibt t, df = n−1 und einen '
            'zweiseitigen p-Wert aus.';
      case 'welch_t':
        return 'Zweistichproben-t-Test bei ungleichen Varianzen '
            '(Welch-Satterthwaite). Robuste Standardwahl, wenn die beiden '
            'Gruppen unterschiedliche Streuungen haben können.';
      case 'paired_t':
        return 'Gepaarter t-Test auf Differenzen innerhalb der '
            'Versuchseinheiten gegen μ₀ = 0. Wird verwendet, wenn dieselben '
            'Einheiten zweimal gemessen werden (vorher/nachher).';
      case 'anova_1':
        return 'Einfaktorielle Varianzanalyse (ANOVA) über K unabhängige '
            'Gruppen. Prüft, ob sich die Gruppenmittelwerte unterscheiden; '
            'gibt eine F-Statistik und einen p-Wert aus.';
      case 'chi2_goodness':
        return 'Chi-Quadrat-Anpassungstest: Stimmen die beobachteten '
            'Häufigkeiten mit einer angenommenen Verteilung überein?';
      case 'chi2_independence':
        return 'Chi-Quadrat-Unabhängigkeitstest auf einer Kontingenztafel — '
            'sind zwei kategoriale Variablen unabhängig?';
      case 'fisher_exact':
        return 'Exakter Test nach Fisher auf einer 2×2-Kontingenztafel. '
            'Exakter hypergeometrischer p-Wert — keine Näherung für große '
            'Stichproben.';
      case 'wilcoxon':
        return 'Wilcoxon-Rangsummentest / Mann-Whitney-U — nichtparametrischer '
            'Zweistichprobentest auf Rängen. Robust gegenüber nicht '
            'normalverteilten Daten.';
      case 'sign_test':
        return 'Gepaarter Vorzeichentest — nichtparametrischer, medianbasierter '
            'Test auf gepaarten Differenzen. Zählt, wie oft `nachher > vorher` '
            'gilt.';
      case 'linreg':
        return 'Lineare Regression nach der Methode der kleinsten Quadrate '
            'y = a·x + b für gepaarte (x, y)-Daten. Gibt Steigung, '
            'Achsenabschnitt und Bestimmtheitsmaß R² aus.';
      case 'poly_fit':
        return 'Polynomiale Regression nach kleinsten Quadraten y = c₀ + c₁x + … + c_d·xᵈ eines gewählten Grades d auf gepaarten (x, y)-Daten. Gibt die Koeffizienten und R² aus.';
      case 'exp_fit':
        return 'Exponentielle Regression nach kleinsten Quadraten y = a·e^(b·x) auf gepaarten (x, y)-Daten (über eine log-lineare Transformation). Gibt a, b und R² aus.';
      case 'normal_dist':
        return 'Normalverteilung (Gauß-Verteilung) N(μ, σ): kumulierte '
            'Wahrscheinlichkeit P(X ≤ x) und das Quantil (Umkehrfunktion der '
            'Verteilungsfunktion) zu einer Wahrscheinlichkeit p.';
      case 'binomial_dist':
        return 'Binomialverteilung B(n, p) über n unabhängige Versuche mit '
            'Erfolgswahrscheinlichkeit p: Erwartungswert n·p, Varianz '
            'n·p·(1−p), die Punktwahrscheinlichkeit P(X = k) und die '
            'kumulierte P(X ≤ k).';
      // --- Constraints-DSL ---
      case 'vars':
        return 'Deklariert ganzzahlige Entscheidungsvariablen und ihren '
            'Wertebereich. Stets die erste Zeile eines CrispMath-DSL-Programms.';
      case 'all_different':
        return 'Globale Bedingung „alle Werte paarweise verschieden". Die '
            'wichtigste CP-Bedingung — deutlich stärkere Propagation als '
            'n·(n-1)/2 paarweise `!=`-Klauseln.';
      case 'no_overlap':
        return 'Disjunktive Ablaufplanung: Aufgaben mit gegebenen '
            'Startvariablen und festen Dauern dürfen sich auf einer einzelnen '
            'Maschine zeitlich nicht überlappen.';
      case 'cumulative':
        return 'Kumulative Ablaufplanung auf einer erneuerbaren Ressource '
            'fester Kapazität. Jede Aufgabe hat eine Dauer und einen '
            'Ressourcenbedarf pro Aufgabe.';
      case 'minimize':
        return 'Zielfunktion: minimiert einen linearen Ausdruck über die '
            'Entscheidungsvariablen. In Kombination mit Bedingungen lassen '
            'sich Optimierungs-CSPs lösen.';
      case 'maximize':
        return 'Zielfunktion: maximiert einen linearen Ausdruck. Spiegelbild '
            'von `minimize` — dasselbe Branch-and-Bound, in entgegengesetzter '
            'Richtung.';
      // --- Round 108 DSL-Globals ---
      case 'at_least':
        return 'Mindestens k der angegebenen `name=Wert`-Bedingungen müssen '
            'gelten. Jede Bedingung wird zu einer booleschen Variablen '
            'reifiziert und ihre Summe nach unten beschränkt.';
      case 'at_most':
        return 'Höchstens k der angegebenen `name=Wert`-Bedingungen dürfen '
            'gelten — die reifizierten Bedingungen summieren sich zu '
            'höchstens k.';
      case 'exactly':
        return 'Genau k der angegebenen `name=Wert`-Bedingungen gelten — die '
            'reifizierten Bedingungen summieren sich zu genau k.';
      case 'implies':
        return 'Materiale Implikation über zwei `name=Wert`-Bedingungen: Gilt '
            'die erste, muss auch die zweite gelten (a=1 ⇒ b=2).';
      case 'gcc':
        return 'Globale Kardinalität: Jeder aufgeführte Wert muss genau so oft '
            'unter den Variablen vorkommen (Wert 1 zweimal, Wert 2 einmal, …).';
      case 'among':
        return 'Die deklarierte Variable c ist gleich der Anzahl der '
            'aufgeführten Variablen, die einen Wert aus der angegebenen Menge '
            'annehmen.';
      case 'nvalue':
        return 'Die deklarierte Variable c ist gleich der Anzahl VERSCHIEDENER '
            'Werte der aufgeführten Variablen. Minimiere c, um möglichst wenige '
            'zu verwenden.';
      case 'at_most_in_a_row':
        return 'Keine Folge von mehr als `max` aufeinanderfolgenden `Wert`en '
            'in der Sequenz — kompiliert zu einem kleinen endlichen Automaten '
            '(regular-Bedingung).';
      case 'value_precedence':
        return 'Symmetriebrechung: Wert order[i+1] darf nicht vor order[i] '
            'erstmals auftreten. Fasst vertauschbare Werte zusammen (z. B. '
            'Kartenfarben), sodass die Aufzählung nur einen Vertreter je '
            'Klasse listet.';
      case 'table':
        return 'Das Tupel (x, y, z) muss einer der aufgeführten Zeilen '
            'entsprechen. Kodiert beliebige Relationen: Kompatibilitätsmatrizen, '
            'erlaubte Kombinationen, Hinweistabellen für Logikrätsel.';
      case 'element':
        return 'Indizierter Zugriff: list[idx] == value, mit 0-basiertem '
            'Index. Modelliert Indirektion wie „die Kosten der gewählten '
            'Option sind v".';
      case 'diff_n':
        return 'Überschneidungsfreie 2D-Rechtecke: jedes Tupel platziert ein '
            'w×h-Rechteck an der unteren linken Ecke (x, y). Modelliert '
            'Packprobleme, Parkettierungen und Grundrisse; der DSL-Tab '
            'zeichnet die gefundene Anordnung maßstabsgetreu.';
      case 'circuit':
        return 'Eine einzige Hamilton-Rundreise über Nachfolgervariablen: '
            'next[i] ist der nach Knoten i besuchte Knoten; die Tour muss '
            'jeden Knoten genau einmal erreichen und zum Start zurückkehren. '
            'Modelliert Rundreise- und Routingprobleme; der DSL-Tab zeichnet '
            'die Tour als gerichteten Knotengraphen. `subcircuit` erlaubt '
            'unbesuchte Knoten (Schleifen).';
      case 'soft':
        return 'Eine MaxCSP-Präferenz: Der Löser erfüllt sie, wenn möglich, '
            'und sie trägt ihr Gewicht (Standard 1) zur Bewertung bei. Bei '
            'widersprüchlichen Präferenzen gewinnt die Zuweisung mit dem '
            'höchsten erfüllten Gesamtgewicht. Der DSL-Tab zeigt einen '
            'Erfüllungswert und welche Präferenzen galten.';
      case 'set_var':
        return 'Mengenvariablen wählen eine Teilmenge eines ganzzahligen '
            'Universums — Team-/Ausschusswahl. Deklaration mit `set S from '
            'lo..hi`, dann formen: `card(S) = k` (auch `<=`, `in a..b`), '
            '`subset(A, B)`, `disjoint(A, B)`, `setEquals(A, B)`, `S contains '
            'e`, `S excludes e`. Lösungen erscheinen als Chip-Gruppen.';
      // --- Sudoku-Varianten ---
      case 'dot':
        return 'Skalarprodukt (Punktprodukt) zweier gleich langer Vektoren: Σ aᵢ·bᵢ. Ergibt einen Skalar.';
      case 'cross':
        return 'Kreuzprodukt zweier 3-Vektoren: der zu beiden orthogonale Vektor mit Länge |a||b|sin θ.';
      case 'norm':
        return 'Euklidische Länge (2-Norm) eines Vektors: √(Σ vᵢ²).';
      case 'unit':
        return 'Einheitsvektor in Richtung von v: v / norm(v). Gleiche Richtung, Länge 1.';
      case 'mod':
        return 'Modulo: der Rest von a ÷ n. Die `mod`-Taste fügt den Operator zwischen zwei ganze Zahlen ein.';
      case 'nth_root':
        return 'Die n-te Wurzel von x, also x^(1/n). Die Taste öffnet einen kleinen Dialog für den Grad n und den Radikanden x.';
      case 'sin':
        return 'Sinus von x (x im Bogenmaß).';
      case 'cos':
        return 'Kosinus von x (x im Bogenmaß).';
      case 'tan':
        return 'Tangens von x = sin(x)/cos(x) (x im Bogenmaß).';
      case 'asin':
        return 'Arkussinus (Umkehrfunktion des Sinus): der Winkel, dessen Sinus x ist.';
      case 'acos':
        return 'Arkuskosinus: der Winkel, dessen Kosinus x ist.';
      case 'atan':
        return 'Arkustangens: der Winkel, dessen Tangens x ist.';
      case 'sinh':
        return 'Sinus hyperbolicus: (eˣ − e⁻ˣ)/2.';
      case 'cosh':
        return 'Kosinus hyperbolicus: (eˣ + e⁻ˣ)/2.';
      case 'tanh':
        return 'Tangens hyperbolicus: sinh(x)/cosh(x).';
      case 'asinh':
        return 'Areasinus hyperbolicus (Umkehrfunktion des Sinus hyperbolicus).';
      case 'acosh':
        return 'Areakosinus hyperbolicus.';
      case 'atanh':
        return 'Areatangens hyperbolicus.';
      case 'ln':
        return 'Natürlicher Logarithmus (Basis e) von x.';
      case 'log':
        return 'Dekadischer Logarithmus (Basis 10) von x.';
      case 'exp':
        return 'Exponentialfunktion e^x.';
      case 'abs':
        return 'Betrag von x — auch der Betrag einer komplexen Zahl.';
      case 'sqrt':
        return 'Quadratwurzel von x (Hauptwert, nicht-negativer Zweig).';
      case 'pi':
        return 'Die Kreiszahl π ≈ 3,14159 — Umfang eines Kreises geteilt durch seinen Durchmesser. Die Taste fügt das Symbol ein.';
      case 'imaginary_unit':
        return 'Die imaginäre Einheit i mit i² = −1. Intern als SymEngines I dargestellt.';
      case 'euler_gamma':
        return 'Die Euler-Mascheroni-Konstante γ ≈ 0,57722 — der Grenzwert von (Σ 1/k − ln n) für n → ∞.';
      case 'infinity':
        return 'Positive Unendlichkeit ∞ — als Grenze in Grenzwerten und uneigentlichen Integralen, nicht als Rechenwert.';
      case 'sudoku_regular':
        return 'Klassische Sudoku-Regeln: Jede Zeile, Spalte und Box enthält '
            'jede Ziffer genau einmal. Vorlagen gibt es für 4×4, 6×6, 8×8, '
            '9×9, 10×10, 12×12, 15×15 und 16×16.';
      case 'sudoku_x':
        return 'Sudoku-X: reguläre Sudoku-Regeln plus die beiden '
            'Hauptdiagonalen sind ebenfalls allDifferent. Wird als '
            '8×8-Vorlage geliefert.';
      case 'sudoku_disjoint':
        return 'Disjunkte Gruppen: reguläre Regeln plus eine zusätzliche '
            'allDifferent-Bedingung über die Zellen an derselben Position '
            'innerhalb der Box über alle Boxen hinweg.';
      case 'sudoku_killer':
        return 'Killer-Sudoku: keine Vorgaben; stattdessen ist das Gitter in '
            '„Käfige" unterteilt, jeder Käfig allDifferent und mit einer '
            'gegebenen Zielsumme.';
      case 'eq_op':
        return 'Gleichheitstest — gibt true zurück, wenn beide Seiten denselben Wert ergeben.';
      case 'ne_op':
        return 'Ungleichheitstest — gibt true zurück, wenn die beiden Seiten verschieden sind.';
      case 'lt_op':
        return 'Strikter Kleiner-als-Vergleich.';
      case 'le_op':
        return 'Kleiner-gleich-Vergleich.';
      case 'gt_op':
        return 'Strikter Größer-als-Vergleich.';
      case 'ge_op':
        return 'Größer-gleich-Vergleich.';
      case 'and_op':
        return 'Logische Konjunktion — nur true, wenn beide Operanden true sind.';
      case 'or_op':
        return 'Logische Disjunktion — true, wenn mindestens ein Operand true ist.';
      case 'not_op':
        return 'Logische Negation — kehrt true zu false um und umgekehrt.';
      case 'xor_op':
        return 'Exklusives Oder — true, wenn genau ein Operand true ist.';
      case 'if_cond':
        return 'Bedingte Auswertung — wertet die Bedingung aus, gibt den then-Zweig bei true, den else-Zweig bei false zurück.';
      default:
        return null;
    }
  }

  @override
  String? functionRefExampleHint(String id, int index) {
    const hints = <String, List<String>>{
      'solve': [
        'In CrispMath liefert `solve(x^2 - 1, x)` eine Liste der Nullstellen '
            'im Python-Stil zurück. Der zugrunde liegende Aufruf ist '
            'SymEngines `solve()` (der Zweig für rationale Nullstellen bei '
            'Polynomen), von der Bridge umschlossen und zurück in eine '
            'Dart-Zeichenkette serialisiert.',
        '`=` in der Eingabe wird als Gleichungssyntax akzeptiert — der '
            'Präprozessor normalisiert `lhs = rhs` vor dem Bridge-Aufruf zu '
            '`lhs - rhs`.',
        'Komplexe Nullstellen kommen als SymEngines Literal `I` zurück. '
            'Verwendet man sie in weiteren Aufrufen (z. B. `expand((-I)*(I))`), '
            'hält die Bridge sie symbolisch.',
        'Auch polynomiale UNGLEICHUNGEN werden gelöst: Die Nullstellen teilen die Zahlengerade in Intervalle, das Vorzeichen je Intervall entscheidet. Auch ≤/≥, exakte Wurzel-Grenzen und die Fälle ≠ / Einzelpunkt / ℝ / ∅.',
      ],
      'expand': [
        'In CrispMath liefert `expand((x + 1)^2)` die binomische Entwicklung. '
            'Der zugrunde liegende Aufruf ist SymEngines `expand()`, das '
            '`Pow`- und `Mul`-Knoten auflöst und gleichartige Terme '
            'zusammenfasst.',
        'Die Koeffizienten entsprechen Zeile 5 des Pascalschen Dreiecks: '
            '1, 5, 10, 10, 5, 1, jeweils multipliziert mit der passenden '
            'Potenz von 2.',
        'Die dritte binomische Formel (Differenz von Quadraten) — nützlich im '
            'Wechselspiel mit `factor`, um zwischen den Formen zu wechseln.',
      ],
      'simplify': [
        'In CrispMath kürzt `simplify` den gemeinsamen Faktor `(x - 2)`. Der '
            'zugrunde liegende Aufruf ist SymEngines `simplify()`, das '
            '`rational_simplify` sowie eine kleine Sammlung von '
            'Umformungsregeln versucht.',
        'Zusammenfassen gleichartiger Terme bei polynomieller Eingabe — '
            'intern ist das einfach `expand`, gefolgt vom Zusammenführen der '
            'Koeffizienten.',
        'Pythagoreische Identität; SymEngine wendet die trigonometrische '
            'Umformungsregel an, bevor das Literal `1` zurückgegeben wird.',
      ],
      'factor': [
        'In CrispMath liefert `factor(x^2 - 1)` die Faktorisierung als '
            'Differenz von Quadraten. Der zugrunde liegende Aufruf ist '
            'SymEngines `factor()`, das für univariate Polynome über Q '
            'Berlekamp / Cantor–Zassenhaus verwendet.',
        'Identität für Summe/Differenz von Kuben: ein Linearfaktor mal ein '
            'über Q irreduzibles quadratisches Polynom.',
        'Die Faktorisierung endet bei der Irreduzibilität über Q — `x^2 + 1` '
            'zerfällt nicht weiter, ohne komplexe Nullstellen zuzulassen.',
      ],
      'diff': [
        'In CrispMath wendet `diff(...)` die Potenz- und Konstantenregel '
            'termweise an. Der zugrunde liegende Aufruf ist SymEngines '
            '`diff()`, das den Ausdrucksbaum durchläuft und einen neuen '
            'symbolischen `Add`-Knoten erzeugt.',
        'Kettenregel: SymEngine wendet `diff(sin(u))/du * du/dx` für das '
            'innere `u = x^2` an.',
        'Produktregel — beachte, dass SymEngine das Ergebnis unfaktorisiert '
            'lässt. Durch `factor` geleitet, wird `exp(x)` ausgeklammert.',
      ],
      'integrate': [
        'In CrispMath delegiert das unbestimmte `integrate(...)` an '
            'SymEngines `integrate()`. Partielle Integration wird automatisch '
            'angewandt, wenn ein Faktor zu einem Polynom differenziert.',
        'Bestimmte Form: Hat SymEngine eine geschlossene Stammfunktion, wendet '
            'es den Hauptsatz der Differential- und Integralrechnung an. '
            'Schlägt das symbolisch fehl, fällt CrispMath auf die Simpson-Regel '
            '(200 Streifen) zurück.',
        'Partialbruchzerlegung: 1/(x²-1) = 1/(2(x-1)) - 1/(2(x+1)). SymEngine '
            'erledigt das Abdeckverfahren automatisch.',
      ],
      'subst': [
        'In CrispMath schreibt `subst` den Ausdrucksbaum um und versucht '
            'anschließend einen Vereinfachungsdurchlauf. Der zugrunde liegende '
            'Aufruf ist SymEngines `xreplace()` (reine Variablenersetzung, '
            'kein Mustervergleich).',
        'Numerische Konstanten `pi`, `e` und die imaginäre Einheit `I` werden '
            'von SymEngine erkannt und über die trigonometrische Identität '
            'gefaltet.',
        'Die Ersetzung ist symbolisch — unbeteiligte freie Variablen `a` und '
            '`b` bleiben unverändert erhalten.',
      ],
      'limit': [
        'In CrispMath ist `limit(...)` ein numerisches Verfahren: Die Bridge '
            'wertet den Ausdruck an einer Folge von Punkten aus, die gegen '
            '`point` konvergieren, und meldet den Grenzwert, sobald '
            'aufeinanderfolgende Stichproben bis zur Arbeitsgenauigkeit '
            'übereinstimmen. Keine symbolische Reihenentwicklung.',
        'Das Literal `oo` ist SymEngines Unendlichkeits-Sentinel — der '
            'Präprozessor erkennt es vor dem Dispatch. Verwende `-oo` für '
            'negative Unendlichkeit.',
        'Strebt gegen die eulersche Zahl. Da der Weg numerisch ist, ist das '
            'Ergebnis eine Gleitkommazahl — verwende `e(N)` für die '
            'hochpräzise Konstante.',
      ],
      'gcd': [
        'In CrispMath nutzt der ganzzahlige `gcd(...)` die euklidische '
            'Rekursion gcd(a, b) = gcd(b, a mod b). Der zugrunde liegende '
            'Aufruf ist SymEngines `gcd()`, das im ganzzahligen Fall an GMPs '
            '`mpz_gcd` weiterreicht.',
        'Polynom-GGT über den Subresultanten-PRS-Algorithmus. Nützlich als '
            'Vorstufe zu `simplify` für Kürzungen.',
        'Konvention: `gcd(0, n) = |n|`. Entspricht der mathematischen '
            'Definition, die 0 als Vielfaches jeder ganzen Zahl behandelt.',
      ],
      'lcm': [
        'In CrispMath wird das ganzzahlige `lcm(...)` über die Identität '
            '`lcm(a, b) = |a*b| / gcd(a, b)` berechnet. Der zugrunde liegende '
            'Aufruf ist SymEngines `lcm()`, das an GMPs `mpz_lcm` delegiert.',
        '36 = 2²·3², die Vereinigung der Primpotenzfaktoren aus 12 = 2²·3 und '
            '18 = 2·3².',
        'Das Polynom-kgV wählt das Vielfache höheren Grades — `x^2 - 1` '
            'enthält `x + 1` bereits als Faktor.',
      ],
      'polygcd': [
        'In CrispMath führt `polygcd` den euklidischen Algorithmus mit '
            'exakten rationalen Koeffizienten aus (reines Dart). Beide '
            'Polynome teilen den Faktor `x - 1`; das Ergebnis wird normiert.',
        'Teilerfremde Polynome ergeben die normierte Konstante 1.',
      ],
      'polydiv': [
        'Exakte Division — der Rest ist null. '
            '`x² - 1 = (x + 1)(x - 1)`.',
        'Nicht-exakt: `x² + 3x + 5 = (x + 2)(x + 1) + 3`.',
      ],
      'polyresultant': [
        'Berechnet als Determinante der Sylvester-Matrix. Sie verschwindet '
            'hier, weil beide bei `x = 1` null werden.',
        'Eine von null verschiedene Resultante bestätigt, dass die beiden '
            'Polynome über ℚ teilerfremd sind.',
      ],
      'polydiscriminant': [
        'Für `x² + bx + c` ist die Diskriminante `b² − 4c` — hier 25 − 24 = '
            '1. CrispMath verwendet `(−1)^(n(n−1)/2)·Res(p, p′)/aₙ`.',
        '`(x − 2)²` hat eine doppelte Nullstelle, daher ist die Diskriminante '
            '0.',
      ],
      'polyfactor': [
        'In CrispMath reduziert `polyfactor` das Polynom modulo k, führt eine '
            'quadratfreie Zerlegung und anschließend Berlekamps Algorithmus '
            'aus (reines Dart). Koeffizienten erscheinen als Reste in [0, k), '
            'daher steht `x − 1` modulo 5 als `x + 4`.',
        '`x⁴ + 1` ist über ℚ irreduzibel, modulo 2 jedoch eine reine '
            '4. Potenz — die quadratfreie Zerlegung gewinnt die Vielfachheit '
            'zurück.',
        'Über 𝔽₂ irreduzibel — ein primitives Polynom zur Konstruktion von '
            'GF(8). Ein einzelner Faktor wird unverändert zurückgegeben.',
      ],
      'gamma': [
        'Für eine positive ganze Zahl n gilt Γ(n) = (n − 1)!, also '
            'Γ(5) = 4! = 24. Numerisch über SymEngines `basic_evalf` (MPFR) '
            'ausgewertet.',
        'Γ(½) = √π — die Konstante hinter dem Gauß-Integral. Grafikfähig: '
            'zeichne `gamma(x)`, um die Pole bei den nichtpositiven ganzen '
            'Zahlen zu sehen.',
      ],
      'zeta': [
        'Das Basler Problem: ζ(2) = π²/6 ≈ 1,6449. Numerisch über MPFR '
            'ausgewertet.',
        'ζ(4) = π⁴/90. Die Werte an geraden ganzen Zahlen sind alle '
            'rationale Vielfache von Potenzen von π.',
      ],
      'erf': [
        'erf ist ungerade, mit erf(0) = 0 und erf(x) → 1 für x → ∞. '
            'Grafikfähig: zeichne `erf(x)` für die klassische S-Kurve.',
        'Die komplementäre Fehlerfunktion erfc(x) = 1 − erf(x).',
      ],
      'lambertw': [
        'Die Omega-Konstante Ω, die Lösung von Ω·e^Ω = 1. Löst Gleichungen '
            'der Form x·eˣ = c.',
        'W(0) = 0, denn 0·e⁰ = 0.',
      ],
      'beta': [
        'B(2, 3) = 1!·2!/4! = 2/24 = 1/12. Grundlage der Beta-Verteilung in '
            'der Statistik.',
        'B(1, 1) = Γ(1)²/Γ(2) = 1 — eine gleichverteilte Beta-Verteilung.',
      ],
      'besselj': [
        'J₀ bei x = 1. Die Jₙ lösen x²y″ + xy′ + (x² − n²)y = 0 — '
            'schwingende Membranen, Wellenleiter. Über MPFRs `mpfr_jn`. '
            'Grafikfähig: zeichne `besselj(0, x)`.',
        'Jₙ(0) = 0 für n ≥ 1, während J₀(0) = 1.',
      ],
      'bessely': [
        'Die zweite unabhängige Lösung der Bessel-Gleichung; Yₙ(x) → −∞ '
            'für x → 0⁺. Über MPFRs `mpfr_yn`.',
        'Grafikfähig: zeichne `bessely(0, x)` neben `besselj(0, x)`.',
      ],
      'factorial': [
        'In CrispMath sind das Postfix `n!` und `factorial(n)` gleichwertig — '
            'der Präprozessor schreibt das Postfix in den Aufruf um. Für '
            '`n ≤ 1000` rechnen wir in Dart mit `BigInt`-Multiplikation; '
            'darüber hinaus ist der zugrunde liegende Aufruf SymEngines '
            '`factorial()`.',
        '158 Stellen, dank des BigInt-Wegs exakt erhalten — ein Wechsel zu '
            'IEEE-754 würde hier auf 1,0 × 10^157 runden.',
        'Konvention des leeren Produkts: 0! = 1. Notwendig, damit die '
            'Rekursion n! = n · (n-1)! bei 1 endet.',
      ],
      'extrema': [
        'Auch in Worten: `Tiefpunkt von x^2 - 4x`, `Scheitelpunkt von x^2 - 4x`.',
      ],
      'inflection': [
        'Auch in Worten: `Wendepunkte von x^3 - 3x^2`.',
      ],
      'domain': [
        'Auch in Worten: `Definitionsbereich von 1/(x^2 - 4)`.',
      ],
      'tangent': [
        'Auch in Worten: `Tangente an x^2 bei 3`.',
      ],
      'valuerange': [
        'Auch in Worten: `Wertebereich von x^2 - 4x`.',
      ],
      'asymptotes': [
        'Auch in Worten: `Asymptoten von 1/(x - 2)`.',
      ],
      'period': [
        'Auch in Worten: `Periode von sin(2x)`.',
      ],
      'symmetry': [
        'Auch in Worten: `Symmetrie von x^3 - x`.',
      ],
      'areabetween': [
        'Auch in Worten: `Fläche zwischen x^2 und x`.',
      ],
      'arclength': [
        'Auch in Worten: `Bogenlänge von x^2 von 0 bis 1`.',
      ],
      'implicitdiff': [
        'Auch in Worten: `implizite Ableitung von x^2 + y^2 = 25`.',
      ],
      'gradient': [
        'Auch in Worten: `Gradient von x^2 + y^2`.',
      ],
      'solvewithin': [
        'Auch in Worten: `sin(x) = 1/2 zwischen 0 und 2pi`, `x^2 = 4, x > 0`.',
      ],
      'apart': [
        'Auch in Worten: `Partialbruchzerlegung von 1/(x^2 - 1)`.',
        'Was sich dividieren lässt, steht vorn; der Rest wird zerlegt.',
      ],
      'dsolve': [
        'Charakteristische Gleichung r^2 + 3r + 2 = 0 mit den Wurzeln -1 '
            'und -2; jede Wurzel liefert einen Exponentialmodus. Komplexe '
            'Paare ergeben exp*(cos + sin), Doppelwurzeln (C1 + C2*x)*exp.',
        'Homogene Lösung plus partikuläre Polynomlösung über den Ansatz '
            'vom Typ der rechten Seite — alles in exakter rationaler '
            'Arithmetik, ohne Gleitkomma-Drift in den Koeffizienten.',
        '`dsolve` darf fehlen, dy/dx ist y\', und Anfangswerte bestimmen die Konstanten. Andere Buchstaben gehen auch: `dv/dt = -k*v`.',
      ],
      'taylor': [
        'Nur ungerade Potenzen — der Sinus ist eine ungerade Funktion. Die '
            'Entwicklung bricht vor x^8 ab (Restglied O(x^8)); die '
            'Koeffizienten sind (-1)^k/(2k+1)!.',
        '`series(f, x, n)` ist die Kurzform der Maclaurin-Entwicklung '
            '(Entwicklungspunkt 0). Die Koeffizienten der Exponentialreihe '
            'sind 1/k!.',
      ],
      'linsolve': [
        'Jede Gleichung darf als "linke Seite = rechte Seite" oder als '
            'Ausdruck (implizit = 0) geschrieben werden. Gelöst wird exakt '
            'über SymEngines linsolve().',
        'Ergebnisse bleiben exakte Brüche — keine Gleitkomma-Rundung. '
            'Systeme mit unendlich vielen Lösungen liefern eine '
            'Fehlermeldung.',
      ],
      'fibonacci': [
        'In CrispMath sind `fib(n)` und `fibonacci(n)` derselbe Aufruf. Für '
            '`n ≤ 90` nutzen wir eine vorberechnete Tabelle; für größere `n` '
            'ist der zugrunde liegende Aufruf SymEngines `fibonacci()`, das '
            'Fast-Doubling verwendet (O(log n) Multiplikationen über GMP).',
        'Die 50. Fibonacci-Zahl — weit jenseits der Tabellengrenze für kleine '
            'Terme, passt aber noch in eine vorzeichenbehaftete '
            '64-Bit-Ganzzahl.',
        'Wechselt in den GMP-gestützten Weg. Fast-Doubling vermeidet die '
            'lineare Rekurrenz mit O(n), sodass selbst fib(10000) unter einer '
            'Sekunde bleibt.',
      ],
      // --- Zahlentheorie ---
      'isprime': [
        'In CrispMath gibt `isprime(n)` einen booleschen Chip zurück. Der '
            'zugrunde liegende Aufruf ist GMPs `mpz_probab_prime_p` (25 '
            'Miller-Rabin-Runden, Fehlerschranke 4^-25 ≈ 9×10^-16) über '
            'SymEngines `ntheory`-Modul. 2027 ist die 308. Primzahl.',
        '2024 = 2³·11·23.',
        'Die neunte Mersenne-Primzahl, M61. Miller-Rabin braucht selbst in '
            'dieser Größe nur Mikrosekunden — der Aufwand steckt in den '
            'modularen Potenzierungen, nicht in der Bitlänge.',
      ],
      'nextprime': [
        'In CrispMath iteriert `nextprime(n)` von `n+1` aufwärts und testet '
            'jeden Kandidaten. Der zugrunde liegende Aufruf ist SymEngines '
            '`ntheory::nextprime()`, das über kurze Fenster FLINTs Sieb '
            'verwendet, wenn die Lücke groß ist.',
        'Echt größer — `nextprime(p)` ist niemals `p` selbst, auch wenn `p` '
            'prim ist.',
      ],
      'prevprime': [
        'In CrispMath geht `prevprime(n)` von `n-1` abwärts. Der zugrunde '
            'liegende Aufruf ist SymEngines `ntheory::prevprime()`.',
        'Unter 2 existieren keine Primzahlen; die Bridge wirft einen Fehler, '
            'statt einen Sentinel-Wert zurückzugeben. CrispMath zeigt den '
            'Fehler-Chip an.',
      ],
      'factorint': [
        'In CrispMath liefert `factorint(n)` eine dargestellte '
            'Primfaktorzerlegung. Der zugrunde liegende Aufruf ist FLINTs '
            '`fmpz_factor`, vorgelagert über SymEngines ntheory-Wrapper; '
            'CrispMath wandelt die Liste aus (Primzahl, Exponent) in die '
            'Darstellung mit hochgestellten Unicode-Ziffern um.',
        'Die 8. Mersenne-Primzahl, M31. Ein einziger Faktor (sie selbst) — '
            '`factorint` bricht ab, wenn die Eingabe prim ist.',
        'Sonderfall: Per Konvention hat 1 die leere Faktorzerlegung; CrispMath '
            'stellt dies als das Literal `1` dar statt als leere Zeichenkette.',
      ],
      'divisors': [
        'In CrispMath wird `divisors(n)` rein in Dart aus `factorint(n)` '
            'abgeleitet: jedes Produkt von Primzahlpotenzen pᵏ mit '
            '0 ≤ k ≤ Exponent. Die Anzahl ist ∏(eᵢ + 1) — hier '
            '(2+1)(1+1) = 6.',
        '28 ist eine vollkommene Zahl: Die Summe ihrer echten Teiler (alle '
            'außer 28 selbst) ergibt 28.',
      ],
      'totient': [
        'Die vier zu 12 teilerfremden Reste sind {1, 5, 7, 11}. CrispMath '
            'berechnet φ aus der Primfaktorzerlegung über FLINTs '
            '`fmpz_euler_phi`.',
        'Für eine Primzahl p gilt φ(p) = p − 1, da jede kleinere positive '
            'Zahl zu p teilerfremd ist.',
      ],
      'modpow': [
        'Square-and-Multiply über GMPs `mpz_powm` — die Grundoperation '
            'modularer Arithmetik und (im Schulbuch) von RSA / '
            'Diffie-Hellman. Die riesige Zahl `2¹⁰⁰` wird nie explizit '
            'gebildet.',
        'Ein negativer Exponent invertiert zunächst die Basis, daher ist '
            '`modpow(a, -1, m)` gleich `modinv(a, m)` — hier 3⁻¹ ≡ 4 '
            '(mod 11). Fehler, wenn ggT(a, m) ≠ 1.',
      ],
      'modinv': [
        'Das eindeutige x in [0, m) mit a·x ≡ 1 (mod m), über GMPs '
            '`mpz_invert`. Probe: 3·4 = 12 ≡ 1 (mod 11).',
        'Nur Einheiten modulo m sind invertierbar. ggT(2, 4) = 2 ≠ 1, also '
            'existiert kein Inverses.',
      ],
      'jacobi': [
        'Für eine Primzahl n stimmt das Jacobi-Symbol mit dem '
            'Legendre-Symbol überein — hier ist 2 ein quadratischer Rest '
            'modulo 7 (denn 3² ≡ 2). Über GMPs `mpz_jacobi`.',
        'Das Symbol ist genau dann 0, wenn ggT(a, n) ≠ 1; hier ist '
            'ggT(6, 9) = 3.',
      ],
      'cfrac': [
        'In CrispMath führt `cfrac` eine exakte BigInt-Entwicklung über eine '
            'hochpräzise MPFR-Näherung der Konstante aus. Das große Glied 292 '
            'ist genau der Grund, warum der Näherungsbruch 355/113 π so '
            'bemerkenswert gut annähert.',
        'Für eine exakte rationale Zahl ist die Entwicklung endlich — das ist '
            'nichts anderes als der euklidische Algorithmus, der seine '
            'Quotienten protokolliert.',
      ],
      'convergent': [
        'Milü — die Näherung von π durch Zu Chongzhi (5. Jahrhundert), auf '
            'sechs Dezimalstellen genau. CrispMath faltet die ersten k+1 '
            'Teilquotienten von `cfrac` zum Bruch zusammen.',
        'Die Schulbuch-Näherung von π; `convergent(x, 0)` ist der ganzzahlige '
            'Anteil ⌊x⌋.',
      ],
      // --- Hochpräzision ---
      'pi_precision': [
        'In CrispMath ist `pi(N)` ein gesondert behandelter Aufruf, der vor '
            'SymEngine auf den Hochpräzisionspfad geleitet wird. Der zugrunde '
            'liegende Aufruf ist MPFRs `mpfr_const_pi` mit der Genauigkeit '
            '⌈N·log2(10)⌉ + 16 Schutzbits, gefolgt von der Umwandlung ins '
            'Dezimalsystem.',
        'Bei N = 100 beträgt die Arbeitsgenauigkeit ≈ 348 Bit. Die Schutzbits '
            'verhindern, dass die Basisumwandlung gerundete Endziffern '
            'anzeigt.',
      ],
      'e_precision': [
        'In CrispMath spiegelt `e(N)` die Pipeline von `pi(N)` wider: MPFRs '
            '`mpfr_const_e` (das die Taylor-Reihe Σ 1/k! verwendet) mit der '
            'Genauigkeit ⌈N·log2(10)⌉ + 16 Schutzbits, dann die Darstellung '
            'im Dezimalsystem.',
        'Kurz genug zum Merken — nützlich als schnelle Genauigkeitsprobe gegen '
            '`limit((1 + 1/n)^n, n, oo)`.',
      ],
      'sqrt_precision': [
        'In CrispMath ist das zweiargumentige `sqrt(k, N)` der '
            'Hochpräzisionsweg. Der zugrunde liegende Aufruf ist MPFRs '
            '`mpfr_sqrt_ui` mit der Genauigkeit ⌈N·log2(10)⌉ + 16 Schutzbits. '
            'Das einargumentige `sqrt(2)` gibt stattdessen das symbolische '
            '`sqrt(2)` über SymEngine zurück.',
        'Nützlich zur Überprüfung — `sqrt(3, N)` sollte mit unabhängig '
            'hergeleiteten Referenzziffern übereinstimmen.',
      ],
      'eulergamma_precision': [
        'In CrispMath verwendet `EulerGamma(N)` MPFRs `mpfr_const_euler`, das '
            'γ über die Brent-McMillan-Formel (modifizierte Bessel-Funktionen) '
            'auswertet. Die Genauigkeit beträgt ⌈N·log2(10)⌉ + 16 Schutzbits, '
            'passend zur Pipeline von `pi(N)` und `e(N)`.',
        'γ hat keine bekannte geschlossene Form. Die MPFR-Routine ist die '
            'Standard-Referenzimplementierung; CrispMath stellt lediglich die '
            'Ziffernfolge dar.',
      ],
      'evalf': [
        'In CrispMath parst `evalf` einen beliebigen Ausdruck und leitet ihn '
            'durch SymEngines `basic_evalf` mit ⌈N·log2(10)⌉ + 8 Bit. Das '
            'generische Gegenstück zu `pi(N)` / `e(N)` — funktioniert für '
            'Logarithmen, Wurzeln, Summen und die Spezialfunktionen.',
        'Mit Spezialfunktionen kombinierbar für hochpräzise Werte: '
            'ζ(2) = π²/6. Nicht-reelle Ergebnisse werden abgelehnt '
            '(hochpräzises Komplexes ist ein separater Pfad).',
      ],
      // --- Matrizen / Lineare Algebra ---
      'cevalf': [
        'In CrispMath nutzt `cevalf` SymEngines `basic_evalf` auf dem '
            'MPC-(komplexen)-Pfad. (1+i)¹⁰ = 32i. Die imaginäre Einheit ist '
            'das Literal `I`.',
        'Wo `evalf` ein nicht-reelles Ergebnis ablehnt, gibt `cevalf` den '
            'vollen komplexen Wert zurück: √(−2) = i·√2.',
      ],
      'matrix_literal': [
        'In CrispMath wird das Literal `Matrix(...)` vom Matrix-Auswerter '
            'erkannt, bevor die Engine den Ausdruck sieht. Der zugrunde '
            'liegende Aufruf ist SymEngines Konstruktor `DenseMatrix` — das '
            'Zeilen-/Spaltenlayout wird bei der Konstruktion festgelegt.',
        'Zellen bleiben symbolisch — rationale Zahlen werden nicht zu '
            'Gleitkommazahlen reduziert. Dasselbe gilt für freie Symbole: '
            '`Matrix([[a, b], [c, d]])` wird akzeptiert und durch `det` / '
            '`inv` / `rref` propagiert.',
        'Nicht-quadratische Matrizen sind für `transpose` und `rref` in '
            'Ordnung, schlagen aber bei `det` / `inv` fehl, die quadratische '
            'Eingaben erfordern.',
      ],
      'det': [
        'In CrispMath wird `det(M)` als einzelner Skalar ausgewertet. Der '
            'zugrunde liegende Aufruf ist SymEngines `DenseMatrix::det()`, das '
            'den bruchfreien Bareiss-Algorithmus verwendet — exakt für '
            'symbolische/rationale Einträge, ohne Aufblähen durch '
            'Gleitkommazahlen.',
        'Klassisches 3×3-Lehrbuchbeispiel — die Laplace-Entwicklung nach '
            'Kofaktoren liefert in 6 Termen dasselbe Ergebnis.',
        'Symbolische Einträge bleiben unverändert. Bareiss behält das Ergebnis '
            'als SymEngine-`Add` statt als Gleitkommazahl.',
      ],
      'inv': [
        'In CrispMath gibt `inv(M)` `adj(M)/det(M)` zurück. Der zugrunde '
            'liegende Aufruf ist SymEngines `DenseMatrix::inv()`, das den '
            'Gauß-Jordan-Algorithmus über den rationalen Zahlen verwendet — '
            'die Einträge kommen als exakte Brüche zurück, nicht als '
            'Gleitkommazahlen.',
        'Die Einheitsmatrix ist zu sich selbst invers — eine schnelle '
            'Funktionsprobe, dass die Bridge korrekt hin- und zurückrechnet.',
        'Singuläre Eingaben (det = 0) führen zu einem sauberen Fehler, statt '
            'unsinnig große Zahlen zurückzugeben. Der Fehler-Chip erscheint im '
            'Rechnerverlauf.',
      ],
      'transpose': [
        'In CrispMath ist `transpose(M)` auf der Dart-Seite implementiert, '
            'weil die Bridge keinen Einstiegspunkt zum Transponieren '
            'bereitstellt. Wir legen eine neue `SymEngineMatrix` mit '
            'vertauschten Dimensionen an und kopieren die Zellen Element für '
            'Element.',
        'Rechteckige Eingabe: aus einer 2×3 wird eine 3×2 — nützlich für '
            'gepaarte Datenlayouts.',
        'Idempotent bei zweimaliger Anwendung. Bestätigt, dass das Vertauschen '
            'der Zellen den symbolischen Inhalt unverändert lässt.',
      ],
      'rref': [
        'In CrispMath führt `rref` Gauß-Jordan in Dart aus und ruft bei jeder '
            'Zellaktualisierung SymEngines `simplify()` auf. Die Bridge stellt '
            '`rref` nicht direkt bereit, daher durchläuft der Algorithmus die '
            'Spalten von links nach rechts, skaliert die Pivotzeile und '
            'eliminiert dann die Spalte darüber und darunter.',
        'Rangdefiziente Eingabe: Die zweite Zeile reduziert sich zu lauter '
            'Nullen. Nützlich, um lineare Abhängigkeit visuell zu erkennen.',
        'Die Pivot-Skalierung normiert die führenden Einträge auf 1. Die '
            'Erkennung symbolischer Nicht-Null-Werte ist die Schwachstelle — '
            'siehe den Algorithmus-Hinweis in `matrix_evaluator.dart`.',
      ],
      'matrix_arithmetic': [
        'In CrispMath werden binäre Matrixoperationen vom Matrix-Auswerter '
            'verarbeitet, wenn beide Operanden als `Matrix(...)`-Literale '
            'geparst werden. Der zugrunde liegende Aufruf ist SymEngines '
            '`add_dense_dense`; die Subtraktion läuft über `add_dense_dense` '
            'mit elementweiser Negation der rechten Seite.',
        'Die Multiplikation ist das übliche Skalarprodukt Zeile mal Spalte '
            'über SymEngines `mul_dense_dense`. Die Rechtsmultiplikation mit '
            'der Einheitsmatrix ist eine Funktionsprobe.',
        'Die Subtraktion ist elementweise; eine Dimensionsabweichung führt '
            'sauber zum Fehler `Error: matrix - failed: …`.',
      ],
      'eigenvalues': [
        'Symmetrische 2×2-Matrix — geschlossene Lösung über das '
            'charakteristische Polynom. Eigenwerte sind für symmetrische '
            'Matrizen stets reell.',
        'Die Einheitsmatrix hat alle Eigenwerte gleich 1.',
        'Rotationsmatrix — die Eigenwerte sind konjugiert-komplexe Paare '
            '±i. Der QR-Algorithmus behandelt reelle 2×2-Schur-Blöcke.',
      ],
      'eigenvectors': [
        'Der Nullraum von (A − λI). Jedes Vielfache ist ebenfalls ein Eigenvektor.',
      ],
      // --- Statistik ---
      'mean': [
        'In CrispMath wird `mean` von `DescriptiveStats.mean` berechnet (siehe '
            '`lib/engine/statistics.dart`) — eine Summe in einem Durchlauf / '
            'n. Für gepaarte oder gruppierte Daten stellt das Statistik-Modul '
            'außerdem Standardabweichung, Median, Quartile und den '
            'Interquartilsabstand bereit.',
        'Gleitkomma-Eingabe — die Implementierung summiert in `double`, daher '
            'können sehr große oder größenmäßig gemischte Listen einen stabilen '
            'Summationsalgorithmus erfordern, wenn du >15 Stellen brauchst.',
      ],
      'one_sample_t': [
        'In CrispMath liegt `oneSampleT` in `lib/engine/hypothesis_tests.dart`. '
            'Der zugrunde liegende Aufruf berechnet t = (x̄ − μ₀) / (s / √n) und '
            'liest den zweiseitigen p-Wert aus `TDistribution.cdf` mit '
            'df = n − 1 ab.',
        'Die Stichprobe liegt deutlich über μ₀ = 70, daher verwirft der Test '
            'H₀ (Mittelwert = 70) bei α = 0,05. Vergleiche mit `paired_t`, einem '
            'Einstichproben-t-Test des Differenzvektors.',
      ],
      'welch_t': [
        'In CrispMath liegt `welchT` in `lib/engine/hypothesis_tests.dart`. '
            'Der zugrunde liegende Aufruf berechnet die Teststatistik '
            't = (x̄_A − x̄_B) / √(s_A²/n_A + s_B²/n_B), nähert dann die '
            'Freiheitsgrade über Welch-Satterthwaite an und liest den p-Wert '
            'aus `TDistribution.cdf` ab.',
        'Fall mit winziger Stichprobe — der Welch-Freiheitsgrad ≈ 4, obwohl '
            'n_A + n_B = 6, weil die Zweistichproben-t-Verteilung die '
            'Unsicherheit der Varianzschätzung berücksichtigt.',
      ],
      'paired_t': [
        'In CrispMath reduziert sich `pairedT` auf einen Einstichproben-t-Test '
            'des Differenzvektors d = nachher − vorher. Der zugrunde liegende '
            'Aufruf ist derselbe `TDistribution.cdf`-Weg wie bei `welchT`, '
            'jedoch mit df = n - 1 (keine Welch-Korrektur, da nur eine '
            'Varianzschätzung vorzunehmen ist).',
        'Sonderfall: Identische Verschiebungen erzeugen eine Varianz von null '
            'in den Differenzen, was die Implementierung als Grenzfall p = 0 '
            'darstellt statt als NaN.',
      ],
      'anova_1': [
        'In CrispMath zerlegt `anovaOneWay` die Gesamt-Quadratsumme in die '
            'Quadratsumme zwischen den Gruppen und die innerhalb der Gruppen. '
            'Der zugrunde liegende Aufruf ist F = MS_zwischen / MS_innerhalb '
            'mit df1 = K - 1 und df2 = N - K, dann `FDistribution.sf` für den '
            'p-Wert des oberen Endes.',
        'Gleiche Streuung und gut getrennte Mittelwerte erzeugen ein hohes F. '
            'H₀ (alle Mittelwerte gleich) wird bei α = 0,05 verworfen.',
      ],
      'chi2_goodness': [
        'In CrispMath wertet `chiSquareGof` Σ (O - E)² / E aus und liest den '
            'p-Wert des oberen Endes aus `ChiSquaredDistribution.sf` mit '
            'df = k - 1 ab, wobei k die Anzahl der Kategorien ist. Es wird '
            'angenommen, dass die zugrunde liegenden Zellhäufigkeiten ≥ 5 '
            'sind — die Implementierung wendet keine automatische '
            'Yates-Korrektur an.',
        'Perfekte Übereinstimmung → χ² = 0 → H₀ wird bei keinem α verworfen.',
      ],
      'chi2_independence': [
        'In CrispMath berechnet `chiSquareIndependence` die erwarteten '
            'Häufigkeiten aus den Randsummen von Zeile × Spalte '
            '(E_ij = Zeile_i · Spalte_j / Gesamt), dann Σ (O - E)² / E mit '
            'df = (Zeilen - 1) · (Spalten - 1). Der zugrunde liegende p-Wert '
            'stammt aus `ChiSquaredDistribution.sf`.',
        'Starke Konzentration außerhalb der Diagonale → niedriger p-Wert. Bei '
            'dünn besetzten 2×2-Tafeln ist `fisher_exact` vorzuziehen, das '
            'nicht auf der Chi-Quadrat-Näherung für große Stichproben beruht.',
      ],
      'fisher_exact': [
        'In CrispMath zählt `fisherExact` alle 2×2-Tafeln mit denselben '
            'Randsummen auf und summiert die hypergeometrischen '
            'Wahrscheinlichkeiten der Tafeln, die mindestens so extrem wie die '
            'beobachtete sind. Der zugrunde liegende Aufruf berechnet '
            'log-Binomialterme, um einen Überlauf bei großen Summen zu '
            'vermeiden, und potenziert dann; der zweiseitige p-Wert folgt der '
            'Konvention von R (Summe der Endwahrscheinlichkeiten ≤ der '
            'beobachteten).',
        'Symmetrische Tafel → kein Hinweis auf einen Zusammenhang.',
      ],
      'wilcoxon': [
        'In CrispMath fasst `wilcoxonRankSum` beide Stichproben zusammen, '
            'vergibt mittelwertkorrigierte Ränge, summiert die Ränge der '
            'Gruppe A und gibt das z der Normalnäherung aus. Der zugrunde '
            'liegende Aufruf wendet eine Bindungskorrektur auf die Varianz an '
            'und liest den zweiseitigen p-Wert aus der Normalverteilungs-CDF '
            'ab.',
        'Fall mit winziger Stichprobe — die Normalnäherung ist bei '
            'n_A + n_B = 6 grenzwertig. Für sehr kleine Stichproben ist die '
            'exakte Permutationsverteilung vorzuziehen (noch nicht enthalten).',
      ],
      'sign_test': [
        'In CrispMath verwirft `pairedSign` Paare mit Differenz null, zählt '
            'die positiven unter den verbleibenden n und testet gegen '
            'Binomial(n, 0,5). Der zugrunde liegende p-Wert nutzt das exakte '
            'Binomialende — keine Normalnäherung, daher die richtige Wahl für '
            'sehr kleine gepaarte Stichproben.',
        'Ein gebundenes Paar (4 → 4) wird verworfen, sodass n = 3 positive von '
            '3 informativen Paaren übrig bleiben. Der zweiseitige exakte '
            'p-Wert ist 2 · min(Binom(3, 0,5).cdf(3), …).',
      ],
      'linreg': [
        'In CrispMath passt der Reiter „Regression" die Daten über die '
            'geschlossenen Kleinste-Quadrate-Schätzer a = Sxy / Sxx und '
            'b = ȳ − a·x̄ an (siehe `lib/engine/statistics.dart`). Derselbe '
            'Reiter bietet auch polynomielle und exponentielle Modelle.',
        'Punkte, die nahe an y = 2x liegen, ergeben eine Steigung ≈ 2 und ein '
            'R² nahe 1 — eine nahezu perfekte lineare Anpassung.',
      ],
      'poly_fit': [
        'Der Gradregler (2–5) im Regressions-Tab legt d fest; ein höherer Grad passt mehr Krümmung an, birgt aber Überanpassung. Basiert auf Statistics.polynomialFit.',
      ],
      'exp_fit': [
        'Passt Wachstums-/Zerfallsdaten an; intern wird ln(y) gegen x regressiert, daher müssen alle y positiv sein. Basiert auf Statistics.expFit.',
      ],
      'normal_dist': [
        'In CrispMath wertet der Reiter „Verteilungen" die '
            'Verteilungsfunktion der Normalverteilung über die Fehlerfunktion '
            'aus (`Normal.cdf` in `lib/engine/statistics.dart`); x = μ + 2σ '
            'liegt etwa beim 97,7. Perzentil.',
        'Das 0,95-Quantil ist die Umkehrfunktion der Verteilungsfunktion — der '
            'Wert, unter dem 95 % der Masse liegen (≈ μ + 1,645σ). Passt zu '
            '`erf`, das der Verteilungsfunktion zugrunde liegt.',
      ],
      'binomial_dist': [
        'In CrispMath wertet der Reiter „Verteilungen" die binomiale '
            'Wahrscheinlichkeitsfunktion C(n, k)·pᵏ·(1−p)^(n−k) aus '
            '(`Binomial.pmf` in `lib/engine/statistics.dart`); bei einer '
            'Ausschussrate von 10 % unter 20 Stücken ist die wahrscheinlichste '
            'Fehlerzahl der Erwartungswert 2.',
        'Die Verteilungsfunktion summiert die Wahrscheinlichkeitsfunktion von '
            '0 bis k. Hier zeigen ≈ 68 % der Lose höchstens zwei Fehler. Die '
            'Varianz ist n·p·(1−p) = 1,8, also die Standardabweichung ≈ 1,34.',
      ],
      // --- Constraints-DSL ---
      'vars': [
        'In CrispMath wird die Zeile `vars:` von `DslToFlatZinc` geparst '
            '(siehe `lib/engine/csp_solver.dart`) und erzeugt pro Name eine '
            'FlatZinc-Deklaration `var int: x :: …`. Die Bereichsgrenzen sind '
            'konkrete ganze Zahlen; symbolische Wertebereiche werden nicht '
            'unterstützt.',
        'Ein Wertebereich `0..1` modelliert eine boolesche Variable. FlatZinc '
            'hat einen eigenen Typ `var bool` — der Parser greift ihn nicht '
            'auf, aber der Solver verarbeitet die 0/1-Ganzzahl genauso '
            'effizient.',
      ],
      'all_different': [
        'In CrispMath wird `allDifferent` in FlatZincs '
            '`all_different_int([a, b, c])` übersetzt. Der zugrunde liegende '
            'Solver (dart_csp) implementiert die Propagation der '
            'Schrankenkonsistenz über Régins Matching-Algorithmus — bei großen '
            'Argumentlisten deutlich schneller als paarweise.',
        'Die Sudoku-Vorlagen im Sudoku-Modul bauen auf Stapeln von '
            '`allDifferent`-Bedingungen auf — eine pro Zeile, Spalte, Box und '
            'etwaige Variantenzonen.',
      ],
      'no_overlap': [
        'In CrispMath wird `noOverlap` in FlatZincs '
            '`disjunctive([s1, s2, s3], [4, 3, 2])` übersetzt. Der zugrunde '
            'liegende Solver verwendet Edge-Finding plus Vilíms '
            'θ-Baum-Propagator — derselbe Algorithmus wie in MiniZincs '
            'eingebauter Variante.',
        'Klassisches Sequenzierungsproblem auf einer Maschine. In Kombination '
            'mit `minimize` über den Makespan-Ausdruck ergibt sich der optimale '
            'Ablaufplan. Das vollständige DSL-Programm zeigt das zugehörige '
            'Beispiel.',
      ],
      'cumulative': [
        'In CrispMath wird `cumulative` in FlatZincs '
            '`cumulative([starts], [durations], [resources], capacity)` '
            'übersetzt. Der zugrunde liegende Solver verwendet '
            'Timetable-Propagation plus energetisches Schließen — '
            'kapazitätsbewusste Varianten der `noOverlap`-Propagatoren.',
        'Das ressourcenbeschränkte Projektplanungsproblem (RCPSP) stapelt '
            'mehrere `cumulative`-Bedingungen, eine pro Ressourcentyp. Das '
            'Beispiel `dslRcpsp` zeigt ein Projekt mit zwei Ressourcen.',
      ],
      'minimize': [
        'In CrispMath erzeugt `minimize` FlatZincs '
            '`solve minimize __obj__;`, nachdem die Zielvariable durch das '
            'Parsen des linearen Ausdrucks konstruiert wurde. Der zugrunde '
            'liegende Solver verwendet Branch-and-Bound — Zulässigkeitsprüfung, '
            'dann Verschärfen der oberen Schranke bei jeder verbessernden '
            'Lösung.',
        'Siehe das Beispiel `dslCoinChange` — minimiere über eine Summe von '
            'Indikatorvariablen, um die kleinste Menge an Münzen zu finden, '
            'die den Zielbetrag ergibt.',
      ],
      'maximize': [
        'In CrispMath erzeugt `maximize` FlatZincs `solve maximize __obj__;`. '
            'Der zugrunde liegende Solver führt Branch-and-Bound genau wie '
            '`minimize` aus, jedoch mit umgekehrtem Verschärfen der unteren '
            'Schranke.',
        'Klassisches 0/1-Rucksackproblem. Das DSL behandelt dies natürlich als '
            'Deklaration `vars: x_1, ... in 0..1` plus einer linearen '
            'Kapazitätsbedingung und einer linearen Zielfunktion.',
      ],
      'at_least': [
        'Bedingungen können jeden Wert betreffen, nicht nur boolesche — '
            '`atLeast(1, a=3, b=5)` bedeutet, a ist 3 oder b ist 5 (oder '
            'beides).',
      ],
      'at_most': [
        'Kombiniere mit `atLeast` über denselben Bedingungen für eine exakte '
            'Anzahl, oder verwende direkt `exactly`.',
      ],
      'exactly': [
        'Das Arbeitspferd der Logikrätsel — „genau eine Person besitzt die '
            'Katze", „genau zwei Häuser sind blau" usw.',
      ],
      'implies': [
        'Ketten von `implies` kodieren die Hinweislogik von Einstein-/'
            'Zebrarätseln. Siehe das Beispiel `logicGrid`.',
      ],
      'gcc': [
        'Klassiker für Dienstpläne und Stundenpläne — lege fest, wie oft jede '
            'Schicht bzw. jeder Wert vorkommt. Siehe das Beispiel '
            '`nurseRostering`.',
      ],
      'among': [
        'Beschränke oder minimiere c, um zu steuern, wie viele Variablen in '
            'eine Kategorie fallen.',
      ],
      'nvalue': [
        'Mit `!=`-Bedingungen der Graph-Nachbarschaft findet das Minimieren '
            'von nvalue die chromatische Zahl. Siehe das Beispiel '
            '`chromaticNumber`.',
      ],
      'at_most_in_a_row': [
        'Kodiert Ermüdungs-/Musterregeln, die reines Zählen nicht ausdrücken '
            'kann. Der Automat hat einen Zustand je Lauflänge 0..max.',
      ],
      'value_precedence': [
        'Füge es jedem Problem mit vertauschbaren Werten hinzu, um die '
            'k!-Umbenennungsduplikate aus der Lösungsmenge zu entfernen.',
      ],
      'table': [
        'Jede Relation ohne saubere Formel passt in eine Tabelle. Siehe das '
            'Beispiel `menuPairing`.',
      ],
      'element': [
        'Kombiniere mit `minimize`/`maximize` über den nachgeschlagenen Wert, '
            'um eine Auswahl unter tabellierten Kosten zu optimieren.',
      ],
      'diff_n': [
        'Koordinatenvariablen müssen deklariert sein; Breite und Höhe sind '
            'ganzzahlige Literale. Die Behältergröße ergibt sich aus den '
            'Wertebereichen der Koordinaten.',
      ],
      'circuit': [
        'Jede Nachfolgervariable muss mit einem Wertebereich deklariert sein, '
            'der 0..n-1 abdeckt. Mit `; labels=…` werden die Knoten im '
            'Diagramm benannt; `subcircuit` erlaubt übersprungene Knoten.',
      ],
      'soft': [
        'Der Rumpf ist ein einfacher Vergleich (`x = 5`, `x < 3`, `x = y`). '
            'Kann nicht mit `minimize`/`maximize` kombiniert werden — beides '
            'sind Zielfunktionen.',
      ],
      'set_var': [
        'Universumselemente sind ganze Zahlen. Kann nicht mit '
            '`minimize`/`maximize` oder `soft(…)` kombiniert werden. '
            'Mitglieder erscheinen als Chips.',
      ],
      'dot': [
        'Das Skalarprodukt ist |a||b|cos θ — genau dann null, wenn die Vektoren orthogonal sind.',
      ],
      'cross': [
        'Rechte-Hand-Regel: x × y = z. Nur für 3-Vektoren definiert.',
      ],
      'norm': [
        'Das 3-4-5-Dreieck. `norm` ist der Betrag, durch den `unit` teilt.',
      ],
      'unit': [
        'Normieren behält die Richtung, verwirft den Betrag — für den Nullvektor undefiniert.',
      ],
      'mod': [
        'Passt zu `modpow` / `modinv` für modulare Arithmetik; `a mod n` ist `a − n·⌊a/n⌋`.',
      ],
      'nth_root': [
        'Die Kubikwurzel von 27. Für n = 2 die eigene √-Taste; `ⁿ√x` deckt jeden Grad ab.',
      ],
      'sin': [
        'Periode 2π, Wertebereich [-1, 1]. Der Rechner interpretiert das Argument im Bogenmaß.',
      ],
      'cos': [
        'Periode 2π, Wertebereich [-1, 1]; cos ist sin um π/2 verschoben.',
      ],
      'tan': [
        'Periode π; undefiniert, wo cos(x)=0 (x = π/2 + kπ).',
      ],
      'asin': [
        'Definitionsbereich [-1, 1], Hauptwertebereich [-π/2, π/2].',
      ],
      'acos': [
        'Definitionsbereich [-1, 1], Hauptwertebereich [0, π].',
      ],
      'atan': [
        'Definitionsbereich alle reellen Zahlen, Hauptwertebereich (-π/2, π/2).',
      ],
      'sinh': [
        'Ungerade Funktion, unbeschränkt; die Kettenlinien-Familie.',
      ],
      'cosh': [
        'Gerade Funktion, Minimum 1 bei x=0; Form einer hängenden Kette.',
      ],
      'tanh': [
        'Ungerade, Wertebereich (-1, 1); häufige Aktivierungsfunktion in neuronalen Netzen.',
      ],
      'asinh': [
        'Definitionsbereich alle reellen Zahlen; asinh(x) = ln(x + √(x²+1)).',
      ],
      'acosh': [
        'Definitionsbereich x ≥ 1; acosh(x) = ln(x + √(x²−1)).',
      ],
      'atanh': [
        'Definitionsbereich (-1, 1); atanh(x) = ½·ln((1+x)/(1−x)).',
      ],
      'ln': [
        'Umkehrung von exp; Definitionsbereich x > 0. ln(e) = 1.',
      ],
      'log': [
        'Definitionsbereich x > 0. Für andere Basen ln(x)/ln(b).',
      ],
      'exp': [
        'Umkehrung von ln; stets positiv, eigene Ableitung.',
      ],
      'abs': [
        'abs(x) = √(x²); für a+bi ergibt √(a²+b²).',
      ],
      'sqrt': [
        'sqrt(x) = x^(1/2). Für andere Grade die Taste ⁿ√x.',
      ],
      'pi': [
        'Für π auf eine gewählte Stellenzahl die Taste π(N) (pi_precision).',
      ],
      'imaginary_unit': [
        'Komplexe Ergebnisse kommen als I zurück — z. B. solve(x² + 1 = 0) → x = ±i.',
      ],
      'euler_gamma': [
        'Fügt EulerGamma ein; für γ auf eine gewählte Stellenzahl die Taste γ(N) (eulergamma_precision).',
      ],
      'infinity': [
        'Fügt das ∞-Symbol ein; mit `lim` oder `∫` für Grenz-/uneigentliches Verhalten kombinieren.',
      ],
      // --- Sudoku-Varianten ---
      'sudoku_regular': [
        'In CrispMath liegt die reguläre Variante in `lib/engine/sudoku.dart` '
            'als `SudokuVariant.regular`. Der zugrunde liegende Solver '
            'instanziiert ein `allDifferent` pro Zeile, Spalte und Box '
            '(insgesamt 27 bei 9×9) und übergibt sie an `dart_csp`.',
      ],
      'sudoku_x': [
        'In CrispMath ist Sudoku-X `SudokuVariant.x` '
            '(`lib/engine/sudoku.dart`). Der zugrunde liegende Solver fügt '
            'zusätzlich zum regulären Trio aus Zeile/Spalte/Box zwei weitere '
            '`allDifferent`-Bedingungen hinzu — eine pro Diagonale.',
      ],
      'sudoku_disjoint': [
        'In CrispMath ist dies `SudokuVariant.disjoint`. Für ein N×N-Gitter '
            'mit √N × √N großen Boxen fügt die Bedingung N weitere '
            '`allDifferent`-Überlagerungen hinzu — eine pro Position innerhalb '
            'der Box. Die 8×8 wird als einzelne Vorlage geliefert.',
      ],
      'sudoku_killer': [
        'In CrispMath ist dies `SudokuVariant.killer`. Der zugrunde liegende '
            'Solver legt über das reguläre Trio aus Zeile/Spalte/Box je Käfig '
            'eine `allDifferent`-Bedingung und je Käfig eine Bedingung '
            '`Summe = Ziel`. Die Killer-Vorlagen für 4×4 und 9×9 werden beide '
            'geliefert.',
      ],
      'eq_op': [
        'Wird zu SymEngines Eq(2, 2) abgesenkt und zu True vereinfacht.',
        'Symbolisch — bleibt als Gleichung, wenn x frei ist.',
      ],
      'ne_op': [
        'Wird zu SymEngines Ne(3, 4) abgesenkt.',
        'Gleiche Werte ergeben false.',
      ],
      'lt_op': [
        'Wird zu SymEngines Lt(2, 5) abgesenkt.',
        'Nicht strikt kleiner — verwende <= für nicht-strikt.',
      ],
      'le_op': [
        'Wird zu SymEngines Le(5, 5) abgesenkt.',
        'Strikt größer besteht den Test nicht.',
      ],
      'gt_op': [
        'Wird zu SymEngines Gt(10, 3) abgesenkt.',
      ],
      'ge_op': [
        'Wird zu SymEngines Ge(5, 5) abgesenkt.',
      ],
      'and_op': [
        'Beide Prädikate gelten → true.',
        'Ein falscher Operand → false.',
      ],
      'or_op': [
        'Ein wahrer Operand genügt.',
      ],
      'not_op': [
        '4 ist keine Primzahl → not false → true.',
        'Negiert die Gleichheit.',
      ],
      'xor_op': [
        'Beide true → xor ist false.',
        'Genau einer true → xor ist true.',
      ],
      'if_cond': [
        '7 ist prim → Bedingung ist true → gibt 100 zurück.',
        '2 ist nicht > 5 → gibt den else-Zweig zurück.',
      ],
    };
    final list = hints[id];
    if (list == null || index < 0 || index >= list.length) return null;
    return list[index];
  }

  @override
  String get settingsWorkedExamples => 'Bibliothek mit Beispielaufgaben';
  @override
  String get libraryTitle => 'Rechner-Bibliothek';
  @override
  String get librarySearchHint => 'Funktionen, Konstanten und Einheiten suchen';
  @override
  String get librarySyntax => 'Schreibweise';
  @override
  String get libraryFunctions => 'Funktionen';
  @override
  String get libraryConstants => 'Konstanten';
  @override
  String get libraryUnits => 'Einheiten';
  @override
  String get libraryRecent => 'Zuletzt verwendet';
  @override
  String get libraryInsert => 'An der Schreibmarke einfügen';
  @override
  String get resultGraph => 'Graph';
  @override
  String get resultFormats => 'Andere Darstellungen';
  @override
  String get functionRefTitle => 'Funktionsreferenz';
  @override
  String get functionRefSearchHint => 'Funktionen durchsuchen…';
  @override
  String get functionRefEmpty => 'Keine Funktion entspricht diesem Filter.';
  @override
  String get functionRefSeeAlso => 'Siehe auch:';
  @override
  String get functionRefTryInCalculator => 'Im Rechner ausprobieren';
  @override
  String get functionRefOpenModule => 'Modul öffnen';
  @override
  String get functionRefSeeWorkedExample => 'Beispielaufgabe ansehen';
  @override
  String get functionRefCatCas => 'Algebra und Analysis';
  @override
  String get functionRefCatNumberTheory => 'Zahlentheorie';
  @override
  String get functionRefCatPrecision => 'Hochpräzision';
  @override
  String get functionRefCatMatrix => 'Matrix';
  @override
  String get functionRefCatGraphing => 'Graphen';
  @override
  String get functionRefCatStatistics => 'Statistik';
  @override
  String get functionRefCatConstraints => 'Bedingungen';
  @override
  String get functionRefCatSudoku => 'Sudoku';
  @override
  String get functionRefCatUnits => 'Einheiten';
  @override
  String get functionRefCatLogic => 'Logik';
  @override
  String get settingsFunctionRef => 'Funktionsreferenz';
  @override
  String get importDataTitle => 'Daten importieren';
  @override
  String get importDataSubtitle =>
      'Füge ein JSON aus einem früheren Export ein, um Verlauf, '
      'Variablen, Funktionen und Einstellungen wiederherzustellen.';
  @override
  String get importDataWarning =>
      'Dies überschreibt den aktuellen Verlauf, Variablen und '
      'Graphfunktionen. Es gibt keine Rückgängig-Funktion — kopiere '
      'vorher den aktuellen Zustand, wenn du ihn behalten möchtest.';
  @override
  String get importDataApply => 'Anwenden';
  @override
  String get importDataEmpty => 'Füge ein JSON ein, um zu importieren.';
  @override
  String get importDataNotObject =>
      'Das JSON muss ein Objekt sein (beginnt mit `{`).';
  @override
  String get importDataApplied => 'Importiert';
  @override
  String get settingsImportData => 'Daten importieren';
  @override
  String get userFunctionsTitle => 'Benutzerdefinierte Funktionen';
  @override
  String get userFunctionsHelp =>
      'Danach in jeder Rechnung verwendbar, etwa f(3) + 1 oder g(f(x))';
  @override
  String get userFunctionsForm =>
      'So schreiben: f(x) = x^2 + 1 oder dist(a, b) = sqrt(a^2 + b^2)';
  @override
  String userFunctionsReserved(String name) =>
      '$name hat schon eine Bedeutung. Wähle einen anderen Namen.';
  @override
  String get userFunctionsAdd => 'Hinzufügen';
  @override
  String get userFunctionsEdit => 'Bearbeiten';
  @override
  String get userFunctionsDelete => 'Löschen';
  @override
  String get settingsUserFunctions => 'Benutzerdefinierte Funktionen';
  @override
  String get onboardingSkip => 'Überspringen';
  @override
  String get onboardingNext => 'Weiter';
  @override
  String get onboardingDone => 'Verstanden';
  @override
  String onboardingPage(int current, int total) => '$current / $total';
  @override
  String get onboardingKeypadTitle => 'Tastenfeld mit Reitern';
  @override
  String get onboardingKeypadBody =>
      'Wechsle zwischen den Reitern Num, Trig, Algebra und Erweitert, um die '
      'gewünschte Operation zu finden. Bei breiteren Fenstern passt das '
      'ganze Tastenfeld auf einen Bildschirm — ohne Reiter.';
  @override
  String get onboardingHistoryTitle => 'Verlauf durchblättern';
  @override
  String get onboardingHistoryBody =>
      'Jede Berechnung wird gespeichert. Nach oben scrollen, um sie '
      'erneut zu sehen, lange drücken zum Kopieren oder erneut '
      'Verwenden, Suchsymbol antippen zum Filtern.';
  @override
  String get onboardingFunctionsTitle => 'Funktion auswählen';
  @override
  String get onboardingFunctionsBody =>
      'Die Tasten mit „Schritte“ im Reiter Algebra '
      'erklären das Ergebnis Regel für Regel.';
  @override
  String get onboardingAnalysisTitle => 'Analyse-Hub';
  @override
  String get onboardingAnalysisBody =>
      'Kurvendiskussion, Ebenen, Kegelschnitte, 3D-Diagramme, Statistik '
      'und der Einheitenrechner finden sich alle im Reiter Analyse.';
  @override
  String get onboardingNotepadTitle => 'Notizblock';
  @override
  String get onboardingNotepadBody =>
      'Mathe wie ein Dokument schreiben — ein Ausdruck pro Zeile, '
      'Ergebnisse in der rechten Spalte. Variablen definieren '
      '(tax = 0.085), frühere Zeilen referenzieren und zusehen, '
      'wie sich alles live aktualisiert.';
  @override
  String get onboardingWorksheetTitle =>
      'Ein Rechner mit Gedächtnis';
  @override
  String get onboardingWorksheetBody =>
      'Beginne mit einem Arbeitsblatt: a = 3, f(x) = x² + a, f(4). Ändere a, und alle Ergebnisse samt verknüpftem Graphen rechnen neu. Prüfpunkt speichern, vergleichen, wiederherstellen und die ganze Sitzung exportieren.';
  @override
  String get onboardingTryWorksheet =>
      'Live-Arbeitsblatt ausprobieren';
  @override
  String get analysisLabsTitle =>
      'Labor';
  @override
  String get aboutOurApps =>
      'Unsere Apps';
  @override
  String get aboutOurAppsIntro =>
      'Weitere Apps desselben Entwicklers. Apps in TestFlight sind kostenlose Betas: Der Link installiert zuerst Apples TestFlight.';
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
      'Bald verfügbar';
  @override
  String get aboutThisApp =>
      'diese App';
  @override
  String get settingsReplayTour => 'Einführungstour erneut anzeigen';
  @override
  String get helpTitle => 'Hilfe';
  @override
  String get helpFunctionsHeading => 'Unterstützte Funktionen';
  @override
  String get helpMatrixHeading => 'Matrix-Syntax';
  @override
  String get helpStepsHeading => 'Schritt-für-Schritt-Lösungen';
  @override
  String get helpMatrixBody =>
      'Matrizen mit `;` als Zeilen- und `,` als Spaltentrenner eingeben:\n\n    [1, 2; 3, 4]\n\nIntern wird das in `Matrix([[1, 2], [3, 4]])` umgewandelt. Operationen: det, inv, transpose, rref, +, -, *.';
  @override
  String get helpStepsBody =>
      'Drei Tasten im Reiter Algebra mit dem Wort „Schritte“ zeigen den Rechenweg:\n\n  • d/dx für Ableitungsschritte\n  • solve für das Lösen von Gleichungen\n  • ∫ für unbestimmte Integration\n\nJede zeigt die angewandte Regel pro Schritt plus das Endergebnis.';

  @override
  String get constantsTitle => 'Konstantenreferenz';
  @override
  String get constantsSearchHint => 'Nach Symbol, Name oder Einheit suchen…';
  @override
  String get constantsNoMatches => 'Keine Konstanten passen zum Filter.';
  @override
  String get constantsAllCategory => 'Alle';
  @override
  String get constantsCategoryMathematical => 'Mathematisch';
  @override
  String get constantsCategoryPhysical => 'Physikalisch';
  @override
  String get constantsCategoryChemistry => 'Chemie';
  @override
  String get constantsCategoryAstronomy => 'Astronomie';
  @override
  String get constantsCopyValue => 'Wert kopieren';
  @override
  String constantsCopiedToast(String symbol) =>
      '$symbol in Zwischenablage kopiert';
  @override
  String get settingsConstants => 'Konstantenreferenz';
  @override
  String get settingsConstantsSubtitle =>
      'Mathematik, Physik, Chemie, Astronomie';

  @override
  String get tabNum => 'Num';
  @override
  String get tabTrig => 'Trig';
  @override
  String get tabCas => 'Algebra';
  @override
  String get tabAdvanced => 'Erweitert';
  @override
  String get keypadGroupNumbers => 'Zahlen';
  @override
  String get keypadGroupStatistics => 'Statistik und Wahrscheinlichkeit';
  @override
  String get keypadGroupMatrices => 'Matrizen und Vektoren';
  @override
  String get keypadGroupLogic => 'Vergleiche und Logik';
  @override
  String get keypadGroupPrimes => 'Primzahlen und Teiler';
  @override
  String get keypadGroupPolynomials => 'Polynome';
  @override
  String get keypadGroupSpecial => 'Spezielle Funktionen';
  @override
  String get keypadGroupDigits => 'Viele Stellen';
  @override
  String get keypadStepsCaption => 'Schritte';
  @override
  String get tabVars => 'Variablen';
  @override
  String get tabBasic => 'Basis';
  @override
  String get tabSymbolic => 'Symbolisch';

  @override
  String? stepNote(StepNote note) {
    final p = note.params;
    switch (note.key) {
      case 'startEquation':
        return 'Wir beginnen mit der gegebenen Gleichung.';
      case 'moveRightSideOver':
        return 'Subtrahieren der rechten Seite von beiden Seiten bringt '
            'die Gleichung in die Standardform `Ausdruck = 0`, sodass der '
            'lineare oder quadratische Löser anwendbar ist.';
      case 'noEqualsSign':
        return 'Kein `=` in der Eingabe; wir behandeln sie als '
            '${p['body']} = 0.';
      case 'doesNotDependOn':
        return 'Die Gleichung hängt nicht von ${p['var']} ab.';
      case 'solveFallthroughSymbolic':
        return 'Keine standardmäßige lineare oder quadratische Form — '
            'die Antwort übernimmt der symbolische Löser.';
      case 'linearIdentifyCoefs':
        return 'Lies den Leitkoeffizienten und den konstanten Term ab — '
            'dies ist eine lineare Gleichung.';
      case 'moveConstant':
        return 'Bringe die Konstante auf die andere Seite.';
      case 'divideByCoef':
        return 'Teile beide Seiten durch den Leitkoeffizienten, um '
            '${p['var']} zu isolieren.';
      case 'quadraticIdentifyCoefs':
        return 'Lies die drei Koeffizienten am Polynom ab. Wir nehmen a aus '
            'der zweiten Ableitung ÷ 2, b aus der ersten Ableitung bei '
            '${p['var']} = 0 und c aus dem Polynom bei ${p['var']} = 0.';
      case 'discriminant':
        return 'Die Diskriminante sagt uns, wie viele reelle Wurzeln es '
            'gibt: positiv → zwei verschiedene reelle Wurzeln; null → eine '
            'Doppelwurzel; negativ → zwei komplex konjugierte Wurzeln.';
      case 'quadFormulaApply':
        return 'Setze a, b und Δ in die Mitternachtsformel ein. Das `±` '
            'liefert beide Wurzeln in einem Schritt.';
      case 'integralPullMinusOut':
        return 'Ziehe das führende Minuszeichen aus dem Integral; der '
            'Rest ist einfach ∫f.';
      case 'exprDoesNotDependOn':
        return '${p['expr']} hängt nicht von ${p['var']} ab.';
      case 'integralIdentityPower1':
        return 'Die Potenzregel für n=1: Erhöhe den Exponenten auf 2 und '
            'teile durch den neuen Exponenten.';
      case 'integralLinearity':
        return 'Integration ist linear: Das Integral einer Summe ist die '
            'Summe der Integrale.';
      case 'integralPullConstantOut':
        return 'Ziehe `${p['const']}` vor das Integral — Konstanten '
            'lassen sich herausziehen.';
      case 'integralReciprocalLog':
        return 'Das Integral von 1/${p['var']} ist der natürliche '
            'Logarithmus des Betrags.';
      case 'integralPowerRule':
        return 'Erhöhe den Exponenten um 1 und teile durch den neuen '
            'Exponenten. Funktioniert für jede Konstante n ≠ −1.';
      case 'uSubLinear':
        return 'Setze u = ${p['u']}; dann ist du = '
            '(${p['slope']})·d${p['var']}.';
      case 'integralStandardAntideriv':
        return 'Verwende die Standard-Stammfunktion für ${p['fn']}.';
      case 'uSubLinearFn':
        return 'Setze u = ${p['u']}; dann ist du = '
            '(${p['slope']})·d${p['var']}. Die Stammfunktion von '
            '${p['fn']} ist die Standardform, ausgewertet an u und durch '
            'die Steigung geteilt.';
      case 'ibpGeneral':
        return 'Setze u = ${p['u']} und dv = ${p['dv']}·d${p['var']}, also v = ${p['v']}.';
      case 'ibpTwice':
        return 'Zweimalige partielle Integration führt auf dasselbe Integral zurück; danach wird umgestellt.';
      case 'uSubGeneral':
        return 'Setze ${p['u']} = ${p['is']}, also d${p['u']} = (${p['du']})·d${p['var']}.';
      case 'halfAngle':
        return 'Mit t = tan(x/2) ist sin(x) = 2t/(1 + t²), cos(x) = (1 − t²)/(1 + t²) und dx = 2/(1 + t²)·dt: ein Bruch aus Polynomen.';
      case 'ownFunction':
        return 'Keine Verbindung der üblichen Funktionen hat diese Ableitung; das Integral hat deshalb eine eigene Funktion.';
      case 'waveProducts':
        return 'Ein Produkt zweier Wellen ist die halbe Summe zweier Wellen, zum Beispiel sin(a)·cos(b) = (sin(a + b) + sin(a − b))/2.';
      case 'ode.startingValues':
        return 'Setze die Anfangswerte in die allgemeine Lösung ein und löse nach den Konstanten auf.';
      case 'ibpLnX':
        final v = p['var']!;
        return 'Setze u = ln($v), dv = d$v. Dann ist du = (1/$v)·d$v und '
            'v = $v, also ∫u·dv = u·v − ∫v·du = $v·ln($v) − ∫1 d$v.';
      case 'ibpXTimesF':
        return 'Setze u = ${p['var']} (also du = d${p['var']}) und '
            'dv = ${p['right']}·d${p['var']}, woraus v = ${p['v']} folgt.';
      case 'ibpRepeated':
        return 'Setze u = ${p['u']} und dv = ${p['right']}·d${p['var']}. '
            'Dann ist du = ${p['n']}·… (eine Potenz von ${p['var']} weniger) '
            'und v = ${p['v']}, sodass das neue Integral eine Potenz von '
            '${p['var']} verliert — Rekursion.';
      case 'uSubNonlinear':
        return 'Setze u = ${p['u']}; dann ist du = '
            '(${p['du']})·d${p['var']}. Der Integrand hat die Form '
            'f(u)·du, daher liefert die Substitution ∫f(u) du = '
            'Standard-Stammfunktion von ${p['fn']} ausgewertet an u'
            '${p['ratio'] == '1' ? '.' : ', mal dem konstanten Faktor ${p['ratio']}.'}';
      case 'integralLogDerivative':
        return 'Der Zähler ist (${p['ratio']})·(d/d${p['var']}[${p['den']}]), '
            'also ist das Integral ${p['ratio']}·ln|${p['den']}|.';
      case 'partialFractions':
        return 'Der Nenner hat unterschiedliche ganzzahlige Nullstellen '
            '${p['roots']}. Die Cover-up-Methode liefert '
            'A_i = P(r_i) / Q\'(r_i) für jede Nullstelle.';
      case 'partialFractionsIntegrate':
        return 'Jedes Stück `A/(x-r)` integriert sich zu A·ln|x-r|.';
      case 'trigArctanForm':
        return 'Setze a² = ${p['aSq']}, also a = ${p['a']}. Die '
            'Standardform liefert (1/a)·arctan(${p['var']}/a).';
      case 'trigArcsinForm':
        return 'Setze a² = ${p['aSq']}, also a = ${p['a']}. Die '
            'Standardform liefert arcsin(${p['var']}/a).';
      case 'integralFallthroughSymbolic':
        return 'Keine standardmäßige Lehrbuchregel passt zu dieser Form '
            '— die Antwort übernimmt der symbolische Integrator.';
      case 'diffIdentity':
        return 'Die Ableitung von ${p['var']} nach sich selbst ist 1.';
      case 'diffSumDifference':
        return 'Leite jeden Summanden einzeln ab; die Ableitung verteilt '
            'sich über `+` und `−`.';
      case 'diffQuotient':
        return 'Für einen Quotienten gilt: Zähler `f′g − fg′`, Nenner '
            'wird quadriert.';
      case 'diffProduct':
        return 'Für ein Produkt: leite jeden Faktor ab und addiere die '
            'Stücke — `(fg)′ = f′g + fg′`.';
      case 'diffPowerSimple':
        return 'Ziehe den Exponenten als Koeffizient herunter und '
            'reduziere den Exponenten um 1.';
      case 'diffPowerChain':
        return 'Ziehe den Exponenten herunter und reduziere ihn um 1, '
            'multipliziere dann mit der Ableitung der inneren Basis — '
            'dieser Faktor `d/d${p['var']}[${p['base']}]` ist die '
            'Kettenregel.';
      case 'diffExponential':
        return 'Wenn die Variable im Exponenten steht, ist die Ableitung '
            'der gleiche Ausdruck mal `ln(Basis)` mal die Ableitung des '
            'Exponenten.';
      case 'diffStandardSimple':
        return 'Wende die Standardableitung für ${p['fn']} an.';
      case 'diffStandardChain':
        return 'Das Argument hängt von ${p['var']} ab, also multipliziere '
            'mit dessen Ableitung (Kettenregel).';
      case 'diffFallthrough':
        return 'Kein Muster einer höherwertigen Regel erkannt für diese '
            'Form.';
    }
    return null;
  }
  // i18n sweep 2026-11-20
  @override
  String get helpGroupArithmetic => 'Arithmetik';
  @override
  String get helpGroupAlgebraicCas => 'Algebra (CAS)';
  @override
  String get helpGroupCalculus => 'Analysis';
  @override
  String get helpGroupTrigElementary => 'Trigonometrie & elementare Funktionen';
  @override
  String get helpGroupVectorTensor => 'Vektoren & Tensoren';
  @override
  String get helpGroupMatrix => 'Matrizen';
  @override
  String get helpFnArithmeticDesc => 'Addieren / subtrahieren / multiplizieren / dividieren';
  @override
  String get helpFnPowerDesc => 'Potenz: 2^10 = 1024';
  @override
  String get helpFnFactorialDesc => 'Fakultät: 5! = 120';
  @override
  String get helpFnAbsDesc => 'Betrag';
  @override
  String get helpFnSolveDesc => 'Gleichung nach einer Variablen lösen';
  @override
  String get helpFnFactorDesc => 'Polynom faktorisieren';
  @override
  String get helpFnExpandDesc => 'Produkt ausmultiplizieren / Potenz entwickeln';
  @override
  String get helpFnSimplifyDesc => 'e in Normalform bringen';
  @override
  String get helpFnSubstDesc => 'v für x in e einsetzen';
  @override
  String get helpFnAnsDesc => 'Letztes Ergebnis';
  @override
  String get helpFnDiffDesc => 'Ableitung von f nach x';
  @override
  String get helpFnDiffStepsDesc => 'Ebenso, aber mit Schritt-für-Schritt-Lösung';
  @override
  String get helpFnIntegralDesc => 'Unbestimmtes Integral (∫-Taste)';
  @override
  String get helpFnDefiniteIntegralDesc => 'Bestimmtes Integral über den ∫-Dialog';
  @override
  String get helpFnIntegralStepsDesc => 'Unbestimmtes Integral mit Schritt-für-Schritt-Lösung';
  @override
  String get helpFnLimitDesc => 'Einseitiger Grenzwert / Grenzwert gegen ∞ (numerisch)';
  @override
  String get helpFnTrigDesc => 'Trigonometrische Funktionen';
  @override
  String get helpFnInverseTrigDesc => 'Arkusfunktionen';
  @override
  String get helpFnHyperbolicDesc => 'Hyperbelfunktionen';
  @override
  String get helpFnLnDesc => 'Natürlicher Logarithmus';
  @override
  String get helpFnLogDesc => 'Zehnerlogarithmus; log(x, b) zur Basis b';
  @override
  String get helpFnRootDesc => 'Quadratwurzel und n-te Wurzel';
  @override
  String get helpFnConstantsDesc => 'Gängige Konstanten';
  @override
  String get helpFnDotDesc => 'Skalarprodukt';
  @override
  String get helpFnCrossDesc => 'Kreuzprodukt (3D-Vektoren)';
  @override
  String get helpFnNormDesc => 'Euklidische Länge';
  @override
  String get helpFnUnitDesc => 'Einheitsvektor';
  @override
  String get helpFnDetDesc => 'Determinante';
  @override
  String get helpFnInvDesc => 'Inverse';
  @override
  String get helpFnTransposeDesc => 'Transponierte';
  @override
  String get helpFnMatrixOpsDesc => 'Elementweise addieren / multiplizieren';
  @override
  String get helpFnStatisticsDesc => 'Analyse → Statistik';
  @override
  String get helpFnNormalDesc => 'Dichte, Verteilungsfunktion, Quantil (z-Wert)';
  @override
  String get helpFnBinomialDesc => 'Wahrscheinlichkeitsfunktion, Verteilungsfunktion, Erwartungswert, Varianz';
  @override
  String get helpFnStatisticsName => 'Statistik-Ansicht';
  @override
  String get helpFnNormalName => 'Normalverteilung';
  @override
  String get helpFnBinomialName => 'Binomialverteilung';
  @override
  String get calcIconCamera => 'Kamera';
  @override
  String get calcIconPhotoLibrary => 'Fotomediathek';
  @override
  String get calcOcrTakePhoto => 'Foto aufnehmen';
  @override
  String get calcOcrSingleFormula => 'Einzelne Formel';
  @override
  String get calcOcrChooseFromGallery => 'Aus Galerie wählen';
  @override
  String get calcOcrDocumentPage => 'Dokumentseite';
  @override
  String get calcOcrDocumentPageSubtitle => 'Layout erkennen, Formelbereiche per OCR lesen';
  @override
  String get calcOcrNoProviderConfiguredYet => 'Noch kein OCR-Anbieter eingerichtet.';
  @override
  String get calcOcrNoProviderConfigured => 'Kein OCR-Anbieter eingerichtet.';
  @override
  String get calcOcrRecognizing => 'Mathematik wird erkannt …';
  @override
  String get calcOcrFailedClearer => 'Texterkennung fehlgeschlagen – versuchen Sie ein schärferes Bild.';
  @override
  String get calcIconAnalyze => 'Analysieren';
  @override
  String get calcIconSolve => 'Lösen';
  @override
  String get calcIconCopy => 'Kopieren';
  @override
  String get calcIconStoreAsVariable => 'Als Variable speichern';
  @override
  String get calcShareLink => 'Link teilen';
  @override
  String get calcLinkCopied => 'Link kopiert';
  @override
  String get calcScanMath => 'Mathe scannen';
  @override
  String get calcWriteMath => 'Mathe schreiben';
  @override
  String get calcIconHelpMode => 'Hilfemodus';
  @override
  String get calcIconDisableHelpMode => 'Hilfemodus beenden';
  @override
  String get calcIconPlainText => 'Klartext';
  @override
  String varViewerClearAllTitle(String section) => '$section: alle löschen';
  @override
  String varViewerClearAllConfirm(String section) => 'Möchten Sie wirklich alle Einträge in „$section“ löschen?';
  @override
  String varViewerClearAllTooltip(String section) => '$section: alle löschen';
  @override
  String get varViewerDeleteVariable => 'Variable löschen';
  @override
  String get varViewerDeleteFunction => 'Funktion löschen';
  @override
  String get stepsNarrate => 'Erzählen';
  @override
  String get stepsNarrateWithAi => 'Mit KI erzählen';
  @override
  String get stepsResult => 'Ergebnis';
  @override
  String get stepsStep => 'Schritt';
  @override
  String get stepsBecomes => 'wird zu';
  @override
  String get stepsSolution => 'Lösung';
  @override
  String get stepsOdeFallbackNote => 'Eine vollständige Schritt-für-Schritt-Lösung gibt es für lineare DGLs mit konstanten Koeffizienten; die Lösung steht oben.';
  @override
  String get historyExplain => 'Erklären';
  @override
  String get historyExplainWithAi => 'Mit KI erklären';
  @override
  String get historyIntegrationMethodNotRecorded => 'Integration (Methode nicht erfasst)';
  @override
  String get cmdPaletteHint => 'Funktionen, Werkzeuge oder Ansichten';
  @override
  String get cmdPaletteNoResults => 'Keine Befehle gefunden';
  @override
  String get unitConvError => 'Fehler';
  @override
  String get unitConvSwap => 'Tauschen';
  @override
  String get unitConvDimArea => 'Fläche';
  @override
  String get unitConvDimVolume => 'Volumen';
  @override
  String get converterCurrency => 'Währung';
  @override
  String get converterData => 'Daten';
  @override
  String get converterEnergy => 'Energie';
  @override
  String get converterPower => 'Leistung';
  @override
  String get converterPressure => 'Druck';
  @override
  String get converterFuel => 'Verbrauch';
  @override
  String get userFunctionsAddFunction => 'Funktion hinzufügen';
  @override
  String get graphPlotType => 'Art der Darstellung';
  @override
  String get graphModeParametric => 'Parametrisch';
  @override
  String get graphModePolar => 'Polar';
  @override
  String get graphModeImplicit => 'Implizit';
  @override
  String get graphModeVectorField => 'Vektorfeld';
  @override
  String get graphBounds => 'Graphbereich';
  @override
  String get graphBoundsXMin => 'x-Minimum';
  @override
  String get graphBoundsXMax => 'x-Maximum';
  @override
  String get graphBoundsYMin => 'y-Minimum';
  @override
  String get graphBoundsYMax => 'y-Maximum';
  @override
  String get graphBoundsInvalid => 'Gib endliche, aufsteigende x- und y-Grenzen ein.';
  @override
  String get graphApplyBounds => 'Bereich übernehmen';
  @override
  String graphFitFailed(String error) => 'Graph konnte nicht eingepasst werden: $error';
  @override
  String get graphFit => 'Graph einpassen';
  @override
  String get graphUndoChange => 'Graphänderung rückgängig';
  @override
  String get graphTraceCurve => 'Kurve verfolgen';
  @override
  String get graphValueTable => 'Wertetabelle';
  @override
  String graphLinkedSlot(int slot, String document) => 'Verknüpft Y$slot: $document';
  @override
  String get graphMissingDocument => 'Fehlendes Dokument';
  @override
  String graphTraceSlot(int slot) => 'Y$slot verfolgen';
  @override
  String get graphTraceHint => 'Kurve antippen oder ziehen. Mit ← / → schrittweise bewegen.';
  @override
  String get graphToolPoint => 'Punkt';
  @override
  String get graphToolTangent => 'Tangente';
  @override
  String get graphToolArea => 'Fläche';
  @override
  String get graphSlope => 'Steigung';
  @override
  String get graphAreaToAxis => 'bis zur x-Achse';
  @override
  String graphAreaToSlot(int slot) => 'bis Y$slot';
  @override
  String get graphAreaNone => 'hier keine endliche Fläche';
  @override
  String get graphSaveImage => 'Als Bild speichern';
  @override
  String get graphImageFailed => 'Das Bild konnte nicht gespeichert werden.';
  @override
  String get graphDataPoints => 'Datenpunkte…';
  @override
  String get graphDataHint => 'Ein Punkt pro Zeile, zum Beispiel aus einer Tabelle: 1; 2,5';
  @override
  String get graphDataInvalid => 'Jede Zeile braucht eine oder zwei Zahlen.';
  @override
  String graphDataCount(int n) => '$n Punkte';
  @override
  String get graphDataShow => 'Punkte zeigen';
  @override
  String get graphFitCurve => 'Kurve anpassen';
  @override
  String get graphFitLinear => 'Gerade';
  @override
  String get graphFitQuadratic => 'Parabel';
  @override
  String get graphFitCubic => 'Kubisch';
  @override
  String get graphFitExponential => 'Exponentiell';
  @override
  String get graphFitLogarithmic => 'Logarithmisch';
  @override
  String get graphFitPower => 'Potenzfunktion';
  @override
  String graphPlayParameter(String name) => '$name animieren';
  @override
  String graphPauseParameter(String name) => '$name anhalten';
  @override
  String graphParameterValue(String name) => 'Wert von $name';
  @override
  String get graphTraceWaiting => 'Verfolgen: warte auf Stützstellen';
  @override
  String get graphUndefined => 'undefiniert';
  @override
  String keypadFace(String key) => key == 'to' ? 'in' : 'Einheit';
  @override
  String? keypadSpokenLabel(String key) => switch (key) {
        'to' => 'umrechnen in',
        'units' => 'Einheiten',
        '⌫' => 'Rücktaste',
        '±' => 'plus minus',
        '√' => 'Quadratwurzel',
        '∛' => 'Kubikwurzel',
        'ⁿ√' => 'n-te Wurzel',
        '^' => 'hoch',
        '×' => 'mal',
        '÷' => 'geteilt durch',
        '·' => 'mal',
        'π' => 'Pi',
        'e' => 'Eulersche Zahl',
        '∞' => 'unendlich',
        '°' => 'Grad',
        'φ' => 'Phi',
        '∫ dx' => 'Integral',
        'd/dx' => 'Ableitung',
        '∫⌄' => 'Integral mit Grenzenauswahl',
        'd/dx⌄' => 'Ableitung Schritt für Schritt',
        'solve⌄' => 'Lösen Schritt für Schritt',
        'Ans' => 'letztes Ergebnis',
        'EXE' => 'berechnen',
        '=' => 'gleich',
        'C' => 'löschen',
        _ => null,
      };
  @override
  String? keypadKeyHint(String key) => switch (key) {
        '±' => 'Unsicherheit, z. B. 5 ± 0.2',
        'to' => 'Umrechnen, z. B. 5 km to mi oder 255 to hex',
        '°' => 'Grad, z. B. sin(30°)',
        'units' => 'Einheit auswählen',
        'C' => 'Eingabe löschen',
        'Ans' => 'Letztes Ergebnis einfügen',
        '%' => 'Prozent: 20% = 0,2; 50 + 10% = 55',
        '/' => 'Dividieren',
        '*' => 'Multiplizieren',
        '-' => 'Subtrahieren',
        '+' => 'Addieren',
        '.' => 'Dezimalpunkt',
        '(' => 'Öffnende Klammer',
        ')' => 'Schließende Klammer',
        'x' => 'Variable x einfügen',
        '^' => 'Potenz, z. B. x^2',
        'frac' => 'Bruchvorlage (Zähler über Nenner)',
        'solve⌄' => 'Gleichung Schritt für Schritt lösen',
        'd/dx⌄' => 'Schritt für Schritt ableiten',
        '∫⌄' => 'Schritt für Schritt integrieren',
        '=' => 'Gleichheitszeichen für Gleichungen, z. B. x^2 = 4',
        ',' => 'Argumenttrenner, z. B. gcd(12, 18)',
        'f(x)' => 'Gespeicherte Funktion einfügen',
        _ => null,
      };
  @override
  String keypadTooltipExample(String example) => 'z. B. $example';
  @override
  String keypadTooltipShortcut(String keys) => 'Tastenkürzel: $keys';
  @override
  String get keypadTabNumHint => 'Ziffern, Grundrechenarten, Potenzen, Wurzeln und π';
  @override
  String get keypadTabTrigHint => 'Trigonometrische, hyperbolische, Logarithmus- und Exponentialfunktionen';
  @override
  String get keypadTabCasHint => 'Lösen, faktorisieren, ausmultiplizieren, vereinfachen, Ableitungen, Integrale und Grenzwerte';
  @override
  String get keypadTabAdvancedHint => 'Statistik, Matrizen, Vergleiche, Zahlentheorie, Polynome und spezielle Funktionen';
  @override
  String get keypadTabVarsHint => 'Gespeicherte Variablen und Funktionen';
  @override
  String get statsDataLabel => 'Daten';
  @override
  String get statsDataSeparators => 'Getrennt durch Leerzeichen, Semikolon oder Zeilenumbruch';
  @override
  String get statsPaste => 'Einfügen';
  @override
  String get statsPasteFromClipboard => 'Aus Zwischenablage einfügen';
  @override
  String statsError(String error) => 'Fehler: $error';
  @override
  String get statsFullPrecision => 'Volle Genauigkeit';
  @override
  String get statsFullPrecisionTitle => 'Zusammenfassung mit voller Genauigkeit';
  @override
  String statsFullPrecisionBody(String mean, String median, String stddev) => 'Mittelwert: $mean\nMedian: $median\nStichproben-Standardabweichung: $stddev';
  @override
  String get statsEnterAtLeastOne => 'Gib oben mindestens eine Zahl ein.';
  @override
  String get statsBestFitLine => 'Ausgleichsgerade:';
  @override
  String statsSlopeA(String value) => 'Steigung a = $value';
  @override
  String statsInterceptB(String value) => 'Achsenabschnitt b = $value';
  @override
  String statsBestFitPolynomial(int degree) => 'Ausgleichspolynom (Grad $degree):';
  @override
  String get statsBestFitExponential => 'Exponentielle Ausgleichsfunktion:';
  @override
  String statsRSquaredLogSpace(String value) => 'R² (logarithmiert) = $value';
  @override
  String get statsModelLinear => 'Linear';
  @override
  String get statsModelPolynomial => 'Polynomiell';
  @override
  String get statsModelExponential => 'Exponentiell';
  @override
  String get statsDegreeLabel => 'Grad: ';
  @override
  String get statsXValues => 'x-Werte';
  @override
  String get statsYValues => 'y-Werte';
  @override
  String get statsNormalDistribution => 'Normalverteilung';
  @override
  String get statsMeanMu => 'Mittelwert μ';
  @override
  String get statsStddevSigma => 'Standardabw. σ';
  @override
  String get statsXForCdf => 'x für P(X ≤ x)';
  @override
  String get statsPForQuantile => 'p für Quantil';
  @override
  String get statsNormalPrompt => 'Gib μ und σ > 0 ein, um Werte der Normalverteilung zu berechnen.';
  @override
  String get statsQuantileP => 'Quantil(p)';
  @override
  String get statsStudentTDistribution => 'Student-t-Verteilung';
  @override
  String get statsDegreesOfFreedomNu => 'Freiheitsgrade ν';
  @override
  String get statsIntervalLowerBound => 'Untere Intervallgrenze';
  @override
  String get statsIntervalUpperBound => 'Obere Intervallgrenze';
  @override
  String get statsTIntervalProbability => 'P(untere ≤ T ≤ obere)';
  @override
  String get statsTPrompt => 'Gib eine positive ganze Zahl ν und endliche Grenzen mit unten ≤ oben ein.';
  @override
  String get statsBinomialDistribution => 'Binomialverteilung';
  @override
  String get statsTrialsN => 'n (Versuche)';
  @override
  String get statsSuccessP => 'p (Erfolg)';
  @override
  String get statsBinomialPrompt => 'Gib n ≥ 0 und 0 ≤ p ≤ 1 ein, um Werte der Binomialverteilung zu berechnen.';
  @override
  String get statsStddevShort => 'Standardabw.';
  @override
  String get statsRejectH0 => 'H₀ wird auf Niveau α verworfen (die Daten sind mit H₀ unvereinbar).';
  @override
  String get statsFailToRejectH0 => 'H₀ wird auf Niveau α nicht verworfen (die Daten sind mit H₀ vereinbar).';
  @override
  String get statsSampleData => 'Stichprobendaten';
  @override
  String get statsHypothesizedMeanLabel => 'Hypothetischer Mittelwert μ₀';
  @override
  String get statsSampleMean => 'Stichprobenmittel x̄';
  @override
  String get statsSampleStddev => 'Stichproben-Standardabw. s';
  @override
  String get statsSampleSize => 'Stichprobenumfang n';
  @override
  String get statsHypothesizedMu => 'Hypothetisches μ₀';
  @override
  String get statsTStatistic => 't-Statistik';
  @override
  String get statsDegreesOfFreedom => 'Freiheitsgrade';
  @override
  String get statsPValueTwoSided => 'p-Wert (zweiseitig)';
  @override
  String get statsPValueUpperTail => 'p-Wert (rechtsseitig)';
  @override
  String get statsPValueLowerTail => 'p-Wert (linksseitig)';
  @override
  String get statsPValueUpper => 'p-Wert (rechts)';
  @override
  String get statsPValueLower => 'p-Wert (links)';
  @override
  String statsSampleN(int n) => 'Stichprobe $n';
  @override
  String get statsMean1 => 'Mittelwert₁ x̄₁';
  @override
  String get statsMean2 => 'Mittelwert₂ x̄₂';
  @override
  String get statsStddev1 => 'Standardabw.₁ s₁';
  @override
  String get statsStddev2 => 'Standardabw.₂ s₂';
  @override
  String get statsSizes => 'Umfänge n₁, n₂';
  @override
  String get statsTStatisticWelch => 't-Statistik (Welch)';
  @override
  String get statsDfWelch => 'FG (Welch-Satterthwaite)';
  @override
  String get statsBefore => 'Vorher';
  @override
  String get statsAfter => 'Nachher';
  @override
  String get statsMeanDifference => 'Mittlere Differenz';
  @override
  String get statsStddevOfDiffs => 'Standardabw. der Differenzen';
  @override
  String get statsPairsN => 'Paare n';
  @override
  String get statsGroupsLabel => 'Gruppen (eine pro Zeile)';
  @override
  String get statsGroupsHelper => 'Jede Zeile ist eine Gruppe, durch Komma oder Leerzeichen getrennt.';
  @override
  String statsGroupLabel(int index, int size) => 'Gruppe $index (n=$size)';
  @override
  String statsGroupMean(String value) => 'Mittelwert $value';
  @override
  String get statsGrandMean => 'Gesamtmittelwert';
  @override
  String get statsSsBetween => 'QS zwischen';
  @override
  String get statsSsWithin => 'QS innerhalb';
  @override
  String get statsDfBetweenWithin => 'FG (zwischen, innerhalb)';
  @override
  String get statsMsBetween => 'MQ zwischen';
  @override
  String get statsMsWithin => 'MQ innerhalb';
  @override
  String get statsFStatistic => 'F-Statistik';
  @override
  String get statsContingencyLabel => 'Kontingenztafel (eine Zeile pro Zeile)';
  @override
  String get statsContingencyHelper => 'Jede Zeile ist eine Tabellenzeile, durch Komma oder Leerzeichen getrennt.';
  @override
  String get statsChiSquareStatistic => 'χ²-Statistik';
  @override
  String get statsGrandTotal => 'Gesamtsumme';
  @override
  String get statsFisherCellsLabel => '2×2-Zellen: a, b, c, d';
  @override
  String get statsFisherCellsHelper => 'Zeile 1 = [a, b]; Zeile 2 = [c, d].';
  @override
  String statsCell(String cell, int row, int col) => '$cell (Zeile$row,Spalte$col)';
  @override
  String get statsPObserved => 'P(beobachtet)';
  @override
  String get statsSignHelper => 'Paare mit Differenz null werden verworfen.';
  @override
  String get statsPositives => 'Positive (vorher > nachher)';
  @override
  String get statsNegatives => 'Negative (vorher < nachher)';
  @override
  String get statsTies => 'Bindungen (ausgeschlossen)';
  @override
  String get statsEffectiveN => 'Effektives n';
  @override
  String get statsWilcoxonHelper => 'p-Wert per Normalapproximation; verlässlich für n ≳ 10.';
  @override
  String get statsRankSum => 'Rangsumme R₁';
  @override
  String get statsZStatistic => 'z-Statistik';
  @override
  String get statsObservedCounts => 'Beobachtete Häufigkeiten';
  @override
  String get statsExpectedCounts => 'Erwartete Häufigkeiten';
  @override
  String get statsTestOneSampleT => 'Einstichproben-t';
  @override
  String get statsTestTwoSampleT => 'Zweistichproben-t (Welch)';
  @override
  String get statsTestPairedT => 'Gepaarter t';
  @override
  String get statsTestAnova => 'ANOVA (einfaktoriell)';
  @override
  String get statsTestChiSquareGof => 'χ²-Anpassungstest';
  @override
  String get statsTestChiSquareIndependence => 'χ²-Unabhängigkeitstest';
  @override
  String get statsTestFisherExact => 'Exakter Fisher-Test 2×2';
  @override
  String get statsTestPairedSign => 'Vorzeichentest (gepaart)';
  @override
  String get statsTestWilcoxon => 'Wilcoxon-Rangsummentest';
  @override
  String get statsSignificanceLevel => 'Signifikanzniveau α';
  @override
  String statsValueCount(int n) => n == 1 ? '1 Wert' : '$n Werte';
  @override
  String statsLeftOut(String items) => 'Keine Zahl, ausgelassen: $items';
  @override
  String get statsNotANumber => 'Keine Zahl';
  @override
  String statsLengthMismatch(int a, int b) => 'Beide Listen brauchen gleich viele Werte (jetzt $a und $b).';
  @override
  String statsNeedValues(int n) => 'Mindestens $n Werte eingeben.';
  @override
  String statsSignificant(String alpha) => 'Statistisch signifikant bei α = $alpha';
  @override
  String statsNotSignificant(String alpha) => 'Nicht statistisch signifikant bei α = $alpha';
  @override
  String get statsOutOfRange => 'Außerhalb des Bereichs';
  @override
  String statsDragChart(String name) => 'Im Diagramm ziehen, um $name zu ändern.';
  @override
  String get statsDragInterval => 'Im Diagramm ziehen, um die Grenzen zu verschieben.';
  @override
  String get statsPredictAt => 'y vorhersagen für x';
  @override
  String get statsXMustDiffer => 'Alle x-Werte sind gleich, daher gibt es keine Steigung.';
  @override
  String get statsYPositive => 'Eine Exponentialkurve braucht y-Werte über 0.';
  @override
  String get statsChartHistogram => 'Histogramm mit Boxplot';
  @override
  String get statsChartScatter => 'Streudiagramm mit Ausgleichskurve';
  @override
  String get statsChartDistribution => 'Verteilung mit markierter Wahrscheinlichkeit';
  @override
  String get statsDistNormal => 'Normal';
  @override
  String get statsDistStudent => 'Student-t';
  @override
  String get statsDistBinomial => 'Binomial';
  @override
  String get statsTestPicker => 'Test';
  @override
  String get conicNotAConicSentence => 'Kein Kegelschnitt.';
  @override
  String get conicHint => 'Eine Gleichung in x und y mit Potenzen bis 2, etwa x²/9 + y²/4 = 1';
  @override
  String get conicGeneralForm => 'Allgemeine Form';
  @override
  String get conicFoci => 'Brennpunkte';
  @override
  String get conicFocus => 'Brennpunkt';
  @override
  String get conicVertices => 'Scheitelpunkte';
  @override
  String get conicVertex => 'Scheitelpunkt';
  @override
  String get conicDirectrix => 'Leitlinie';
  @override
  String get conicAsymptotes => 'Asymptoten';
  @override
  String get conicLines => 'Geraden';
  @override
  String get conicSinglePoint => 'Einzelner Punkt';
  @override
  String get conicNoPoints => 'Keine reellen Punkte';
  @override
  String get conicPlotLabel => 'Graph des Kegelschnitts';
  @override
  String get planeHint => 'Eine Gleichung in x, y und z ohne Potenzen, etwa x + 2y − 2z = 6';
  @override
  String get planeParametricForm => 'Parameterform';
  @override
  String get planeParallelDirections => 'Die beiden Richtungen sind parallel; sie spannen keine Ebene auf.';
  @override
  String get planeViewLabel => 'Die Ebene im Raum';
  @override
  String get conicEquationHeading => 'Gleichung:';
  @override
  String conicType(String kind) => 'Typ: $kind';
  @override
  String conicRotationAngle(String radians, String degrees) => 'Drehwinkel θ = $radians rad ($degrees°)';
  @override
  String conicCenter(String x, String y) => 'Mittelpunkt: ($x, $y)';
  @override
  String conicSemiTransverseAxis(String value) => 'Reelle Halbachse a = $value';
  @override
  String conicSemiConjugateAxis(String value) => 'Imaginäre Halbachse b = $value';
  @override
  String conicSemiMajorAxis(String value) => 'Große Halbachse a = $value';
  @override
  String conicSemiMinorAxis(String value) => 'Kleine Halbachse b = $value';
  @override
  String conicEccentricity(String value) => 'Exzentrizität e = $value';
  @override
  String get conicKindCircle => 'Kreis';
  @override
  String get conicKindEllipse => 'Ellipse';
  @override
  String get conicKindParabola => 'Parabel';
  @override
  String get conicKindHyperbola => 'Hyperbel';
  @override
  String get conicKindDegenerate => 'Entarteter Kegelschnitt';
  @override
  String get conicKindNotAConic => 'Kein Kegelschnitt';
  @override
  String get planeCoordinateFormHeading => 'Koordinatenform:';
  @override
  String planeNormalVector(String vector) => 'Normalenvektor n = $vector';
  @override
  String planeUnitNormal(String vector) => 'Normaleneinheitsvektor n₀ = $vector';
  @override
  String planeHessianNormalForm(String value) => 'Hessesche Normalform: n₀·x = $value';
  @override
  String planeSignedDistance(String value) => 'Vorzeichenbehafteter Abstand zum Ursprung: $value';
  @override
  String get planeAxisIntercepts => 'Achsenschnittpunkte:';
  @override
  String planeAxisIntercept(String axis, String point) => '$axis-Achse: $point';
  @override
  String planeAxisParallel(String axis) => '$axis-Achse: parallel (kein Schnittpunkt)';
  @override
  String get planePointP => 'Punkt P';
  @override
  String get planeDirectionU => 'Richtung U';
  @override
  String get planeDirectionV => 'Richtung V';
  @override
  String get curveAllSlotsFullTitle => 'Alle Funktionsplätze sind belegt';
  @override
  String get curveWhichFunctionReplace => 'Welche Funktion möchtest du ersetzen?';
  @override
  String curveReplacedSlot(int slot) => 'Y$slot ersetzt';
  @override
  String get curveNoSavedFunctions => 'Keine gespeicherten Funktionen vorhanden';
  @override
  String get curveSelectFromSaved => 'Aus gespeicherten Funktionen wählen';
  @override
  String get curveSaveAsFunction => 'Als Funktion speichern';
  @override
  String get valueTableTitle => 'Wertetabelle';
  @override
  String get valueTableFrom => 'Von';
  @override
  String get valueTableTo => 'Bis';
  @override
  String get valueTableStep => 'Schritt';
  @override
  String get valueTableGenerateFailed => 'Werte konnten nicht erzeugt werden. Prüfe Intervall und Ausdruck.';
  @override
  String get valueTableBadInterval => 'Zahlen mit Von ≤ Bis und Schrittweite > 0 eingeben.';
  @override
  String get valueTableTooManyRows =>
      'Größeren Schritt wählen: Eine Tabelle fasst bis zu 501 Zeilen.';
  @override
  String get valueTableCopied => 'Tabelle kopiert';
  @override
  String get valueTableCopyTable => 'Kopieren';
  @override
  String get valueTableCsvCopied => 'CSV kopiert';
  @override
  String get valueTableCopyCsv => 'Als CSV';
  @override
  String get matrixEdTitle => 'Matrix';
  @override
  String get matrixEdRows => 'Zeilen';
  @override
  String get matrixEdColumns => 'Spalten';
  @override
  String get matrixEdInsert => 'Matrix einfügen';
  @override
  String get matrixEdInsertAs => 'oder davon einfügen';
  @override
  String get matrixEdDeterminant => 'Determinante';
  @override
  String get matrixEdInverse => 'Inverse';
  @override
  String get matrixEdTranspose => 'Transponierte';
  @override
  String get matrixEdRowReduced => 'Zeilenstufenform';
  @override
  String get matrixEdEigenvalues => 'Eigenwerte';
  @override
  String get matrixEdEigenvectors => 'Eigenvektoren';
  @override
  String get matrixEdNeedsSquare => 'Braucht gleich viele Zeilen und Spalten';
  @override
  String get matrixEdFewerRows => 'Weniger Zeilen';
  @override
  String get matrixEdMoreRows => 'Mehr Zeilen';
  @override
  String get matrixEdFewerColumns => 'Weniger Spalten';
  @override
  String get matrixEdMoreColumns => 'Mehr Spalten';
  @override
  String matrixEdCell(int row, int column) => 'Zeile $row, Spalte $column';
  @override
  String stepRule(String rule) => stepRuleName(rule, 'de');
  @override
  String get scene3DQuadricCustom => 'Quadrik (benutzerdefiniert)';
  @override
  String get scene3DShortCone => 'Kegel';
  @override
  String get scene3DShortCylinder => 'Zylinder';
  @override
  String get scene3DShortParaboloid => 'Paraboloid';
  @override
  String get scene3DShortHyperboloid1 => 'Hyperboloid (1)';
  @override
  String get scene3DShortHyperboloid2 => 'Hyperboloid (2)';
  @override
  String constraintsMagicSolveFailed(String error) => 'Lösen des magischen Quadrats fehlgeschlagen: $error';
  @override
  String constraintsPackingHeader(int width, int height) => 'Packung · $width × $height';
  @override
  String constraintsSubcircuitHeader(int count) => 'Teilkreis · $count Knoten';
  @override
  String constraintsTourHeader(int count) => 'Rundreise · $count Knoten';
  @override
  String constraintsMoreSolutions(int count) => '… +$count weitere';
  @override
  String get graph3DNoFiniteValues => 'Keine endlichen Werte im abgetasteten Gitter.';
  @override
  String get moduleHelpIconLabel => 'Hilfe';
  @override
  String notepadDisplayDocName(String name) => RegExp(r'^Untitled( \d+)?$').hasMatch(name) ? '$notepadDefaultDocName${name.substring(8)}' : name;
  @override
  String notepadCopyName(String name) => '$name (Kopie)';
  @override
  String notepadTemplateName(String id, String fallback) => switch (id) {'budget' => 'Haushaltsrechner', 'homework' => 'Hausaufgabenhilfe', 'unit_conversion' => 'Einheitenumrechnung', 'statistics' => 'Datenanalyse', 'physics' => 'Physik-Laborbericht', _ => fallback};
  @override
  String notepadTemplateText(String text) => const <String, String>{'Income': 'Einnahmen', 'Expenses': 'Ausgaben', 'Balance': 'Saldo', 'Problem 1': 'Aufgabe 1', 'Problem 2': 'Aufgabe 2', 'Problem 3': 'Aufgabe 3', 'Write the equation here': 'Gleichung hier eingeben', 'Score: count correct answers above': 'Punkte: richtige Antworten oben zählen', 'Length': 'Länge', 'Weight': 'Gewicht', 'Temperature': 'Temperatur', 'Use the unit converter for temperature (offset units)': 'Für Temperaturen den Einheitenumrechner verwenden (Einheiten mit Nullpunktverschiebung)', 'Speed': 'Geschwindigkeit', 'Data': 'Daten', 'Enter your values as assignments': 'Werte als Zuweisungen eingeben', 'Summary': 'Zusammenfassung', 'Constants': 'Konstanten', 'Measurements': 'Messwerte', 'Enter measured values': 'Gemessene Werte eingeben', 'Calculations': 'Berechnungen', 'Kinetic energy': 'Kinetische Energie', 'Potential energy': 'Potenzielle Energie', 'Total energy': 'Gesamtenergie'}[text] ?? text;
  @override
  String notepadLineCount(int n) => n == 1 ? '1 Zeile' : '$n Zeilen';
  @override
  String get notepadWelcomeSample => 'Willkommensbeispiel';
  @override
  String get notepadAdd => 'Hinzufügen';
  @override
  String get notepadNew => 'Neu';
  @override
  String get notepadSearchHint => 'Suchen …';
  @override
  String notepadSearchShownHidden(int shown, int hidden) => '$shown sichtbar · $hidden ausgeblendet';
  @override
  String notepadSearchMatches(int n) => '$n Treffer';
  @override
  String get notepadCloseSearch => 'Suche schließen';
  @override
  String get notepadCamera => 'Kamera';
  @override
  String get notepadTakePhoto => 'Foto aufnehmen';
  @override
  String get notepadSingleFormula => 'Einzelne Formel';
  @override
  String get notepadPhotoLibrary => 'Fotomediathek';
  @override
  String get notepadChooseFromGallery => 'Aus Galerie wählen';
  @override
  String get notepadDocumentPage => 'Dokumentseite';
  @override
  String get notepadDocumentPageSubtitle => 'Layout erkennen, Formelbereiche per OCR lesen';
  @override
  String get notepadNoOcrProvider => 'Kein OCR-Anbieter eingerichtet.';
  @override
  String get notepadOcrFailed => 'OCR fehlgeschlagen.';
  @override
  String get notepadAiTranslate => 'KI-Übersetzung';
  @override
  String get notepadAiDescribePrompt => 'Beschreibe die Mathematik in natürlicher Sprache:';
  @override
  String get notepadAiHint => 'z. B. „Ableitung von x hoch drei minus 4x“';
  @override
  String get notepadScanMath => 'Mathe scannen';
  @override
  String get notepadWriteMath => 'Mathe schreiben';
  @override
  String get notepadExportPdf => 'PDF exportieren';
  @override
  String get notepadExportMenu => 'Exportieren';
  @override
  String get notepadExamplesMenu => 'Vorlagen und Beispiele';
  @override
  String get notepadExportAsPdf => 'Als PDF exportieren';
  @override
  String get notepadLatexInput => 'LaTeX-Eingabe';
  @override
  String get notepadChecked => 'Aktiviert';
  @override
  String get notepadUnchecked => 'Deaktiviert';
  @override
  String get notepadNotes => 'Notizen';
  @override
  String get notepadPinned => 'Angeheftet';
  @override
  String get notepadExpandSection => 'Abschnitt aufklappen';
  @override
  String get notepadCollapseSection => 'Abschnitt zuklappen';
  @override
  String get notepadExpand => 'Aufklappen';
  @override
  String get notepadCollapse => 'Zuklappen';
  @override
  String notepadHiddenLines(int n) => '$n ausgeblendet';
  @override
  String get notepadLinkToGraph => 'Zeile mit Graph verknüpfen';
  @override
  String notepadLineHint(int n) => 'Zeile $n';
  @override
  String get notepadDragToReorder => 'Zum Umordnen ziehen';
  @override
  String get notepadCopy => 'Kopieren';
  @override
  String get notepadExplainWithAi => 'Mit KI erklären';
  @override
  String get notepadBlocked => 'Blockiert';
  @override
  String get notepadCircularReference => 'Zirkelbezug';
  @override
  String get notepadCurrentDocument => 'Aktuelles Dokument';
  @override
  String get notepadDocument => 'Dokument';
  @override
  String get notepadConfirmRename => 'Umbenennen bestätigen';
  @override
  String get notepadCancelRename => 'Umbenennen abbrechen';
  @override
  String get notepadKindVariable => 'Variable';
  @override
  String get notepadKindFunction => 'Funktion';
  @override
  String get notepadKindConstant => 'Konstante';
  @override
  String settingsWorkflowOpenFailed(String error) => 'Workflow konnte nicht geöffnet werden: $error';
  @override
  String get settingsOcrModelsTitle => 'Mathe-OCR-Modelle';
  @override
  String get settingsOcrModelsSubtitle => 'Modelle zur Formelerkennung herunterladen';
  @override
  String get settingsDiagnosticPassed => 'Bestanden';
  @override
  String get settingsDiagnosticFailed => 'Fehlgeschlagen';
  @override
  String get bannerDownloadAppSemantic => 'App herunterladen';
  @override
  String get actionCopy => 'Kopieren';
  @override
  String get examplesSearchSemantic => 'Suchen';
  @override
  String resultEvidenceOriginalDomain(String domain) => 'Ursprünglicher Bereich: $domain';
  @override
  String get aboutFullPrivacyPolicy => 'Vollständige Datenschutzerklärung';
  @override
  String get aboutSourceCode => 'Quellcode:';
  @override
  String get crashReportsTitle => 'Absturzberichte';
  @override
  String crashReportsCount(int count) => 'Absturzberichte ($count)';
  @override
  String get crashReportsSubtitle => 'Prüfen und senden – ohne dein Zutun verlässt nichts das Gerät';
  @override
  String get crashReportOnGitHub => 'Auf GitHub melden';
  @override
  String get crashSendEmail => 'E-Mail senden';
  @override
  String get assistMathTitle => 'Mathe-Assistent';
  @override
  String get assistMathSubtitle => 'Frage übersetzen, Ausdruck prüfen, dann berechnen.';
  @override
  String get assistOpenAssistant => 'Assistent öffnen';
  @override
  String get assistSettingsSaved => 'CrispAssist-Einstellungen gespeichert';
  @override
  String assistConfigured(String model) => 'Eingerichtet ($model)';
  @override
  String get assistNotConfigured => 'Nicht eingerichtet';
  @override
  String get assistCollapse => 'Einklappen';
  @override
  String get assistExpand => 'Ausklappen';
  @override
  String get assistDescription => 'CrispAssist erklärt Ergebnisse und übersetzt natürliche Sprache in Rechensyntax. Es berechnet nie selbst Antworten – die gesamte Mathematik läuft über SymEngine. Du verwendest deinen eigenen API-Schlüssel.';
  @override
  String get assistApiKey => 'API-Schlüssel';
  @override
  String get assistModel => 'Modell';
  @override
  String get assistStop => 'Stopp';
  @override
  String get assistDismiss => 'Ausblenden';
  @override
  String get assistStepNarration => 'Schritterklärung';
  @override
  String get syncDialogTitle => 'Cloud-Synchronisierung';
  @override
  String get syncSettingsConfigured => 'Eingerichtet · Arbeitsbereich-Sicherungen übertragen';
  @override
  String get syncSettingsOff => 'Aus · lokale Arbeit braucht kein Konto';
  @override
  String get syncReplaceTitle => 'Cloud-Sicherung ersetzen?';
  @override
  String get syncReplaceBody => 'Den Arbeitsbereich dieses Geräts als Cloud-Sicherung hochladen. Lade zuerst herunter, um Arbeit von einem anderen Gerät zu prüfen.';
  @override
  String get syncUploadBackup => 'Sicherung hochladen';
  @override
  String get syncUploaded => 'Cloud-Sicherung hochgeladen.';
  @override
  String get syncUploadFailed => 'Hochladen fehlgeschlagen. Prüfe deine Verbindung, lade dann die neueste Sicherung herunter und prüfe sie, bevor du es erneut versuchst.';
  @override
  String get syncNoBackup => 'Keine Cloud-Sicherung vorhanden.';
  @override
  String get syncBackupLoaded => 'Cloud-Sicherung zur Prüfung geladen.';
  @override
  String get syncReadFailed => 'Cloud-Sicherung konnte nicht gelesen werden. Prüfe deine Verbindung und versuche es erneut.';
  @override
  String get syncAccountCreatedConfirm => 'Konto erstellt. Bestätige es per E-Mail, bevor du dich anmeldest.';
  @override
  String get syncAccountCreatedSignedIn => 'Konto erstellt. Du bist angemeldet.';
  @override
  String get syncSignedIn => 'Angemeldet. Du kannst jetzt eine Cloud-Sicherung herunterladen oder hochladen.';
  @override
  String get syncSignUpFailed => 'Registrierung fehlgeschlagen. Prüfe deine Angaben und Verbindung und versuche es erneut.';
  @override
  String get syncSignInFailed => 'Anmeldung fehlgeschlagen. Prüfe E-Mail und Passwort und versuche es erneut.';
  @override
  String get syncConfigured => 'Cloud-Synchronisierung ist eingerichtet. Melde dich an, um deinen Arbeitsbereich zu übertragen.';
  @override
  String get syncConfigureFailed => 'Cloud-Synchronisierung konnte nicht eingerichtet werden. Prüfe deine Verbindung und versuche es erneut.';
  @override
  String get syncConfigureFormatError => 'Gib eine HTTPS-Projekt-URL und einen öffentlichen Publishable- oder Anon-Schlüssel ein.';
  @override
  String get syncConfigureSaveFailed => 'Cloud-Synchronisierung ist verbunden, aber die Einstellungen konnten nicht gespeichert werden. Richte sie nach einem Neustart erneut ein.';
  @override
  String get syncSignedOut => 'Abgemeldet. Dein Arbeitsbereich bleibt auf diesem Gerät gespeichert.';
  @override
  String get syncSignOutFailed => 'Abmelden fehlgeschlagen. Prüfe deine Verbindung und versuche es erneut.';
  @override
  String get syncSignedOutLocally => 'Auf diesem Gerät abgemeldet. Der Server konnte die Abmeldung nicht bestätigen; prüfe deine Verbindung, bevor du dich erneut anmeldest.';
  @override
  String get syncWorking => 'Cloud-Synchronisierung läuft';
  @override
  String get syncConnectFailed => 'Cloud-Synchronisierung konnte keine Verbindung herstellen. Versuche es erneut, wenn du online bist.';
  @override
  String get syncReady => 'Cloud-Synchronisierung ist bereit.';
  @override
  String get syncNotConfigured => 'Cloud-Synchronisierung ist nicht eingerichtet. Gib öffentliche Projekteinstellungen ein, um fortzufahren.';
  @override
  String get syncOffBody => 'Cloud-Synchronisierung ist aus. Deine Arbeit bleibt auf diesem Gerät. Lokale Arbeitsblätter, Prüfpunkte und Sicherungsdateien funktionieren ohne Konto. Richte ein eigenes Projekt nur ein, wenn du Cloud-Sicherungen möchtest.';
  @override
  String get syncProjectUrl => 'Supabase-Projekt-URL';
  @override
  String get syncPublicKey => 'Öffentlicher Publishable- oder Anon-Schlüssel';
  @override
  String get syncConfigureButton => 'Cloud-Synchronisierung einrichten';
  @override
  String get syncEmail => 'E-Mail';
  @override
  String get syncPassword => 'Passwort';
  @override
  String get syncLogIn => 'Anmelden';
  @override
  String get syncSignUp => 'Registrieren';
  @override
  String syncLoggedInAs(String email) => 'Angemeldet als $email';
  @override
  String get syncPull => 'Herunterladen';
  @override
  String get syncPush => 'Hochladen';
  @override
  String get syncSignOut => 'Abmelden';
  @override
  String get backupDialogTitle => 'Arbeitsbereich-Sicherungen';
  @override
  String backupFailed(String error) => 'Sicherung fehlgeschlagen: $error';
  @override
  String get backupWorksheetsImported => 'Arbeitsblätter importiert; abweichende Versionen wurden getrennt behalten.';
  @override
  String get backupWorkspaceRestored => 'Arbeitsbereich wiederhergestellt. Die vorherige Arbeit findest du unter „Vorheriger Arbeitsbereich“.';
  @override
  String get backupIntro => 'Speichere eine portable Sicherung in Dateien, iCloud Drive oder bei einem anderen Anbieter. Öffne sie auf einem anderen Gerät, um deine Arbeit zu übertragen. Automatische Cloud-Synchronisierung erfordert ein eingerichtetes Backend.';
  @override
  String backupContents(int worksheets, int checkpoints) => '$worksheets Arbeitsblätter und $checkpoints Prüfpunkte in dieser Sicherung.';
  @override
  String get backupRestoreExplanation => '„Arbeitsblätter importieren“ behält aktuelle Einstellungen und Graphen und bewahrt beide Versionen geänderter Dokumente. „Arbeitsbereich ersetzen“ stellt alle gespeicherten Einstellungen, Verlauf, Funktionen, Graphen und Arbeitsblätter wieder her. Vorher wird eine Wiederherstellungssicherung gespeichert.';
  @override
  String backupDocRows(String name, int rows) => '$name: $rows Zeilen';
  @override
  String get backupSave => 'Sicherung speichern';
  @override
  String get backupOpen => 'Sicherung öffnen';
  @override
  String get backupNoRecovery => 'Keine Wiederherstellungssicherung vorhanden.';
  @override
  String get backupPreviousWorkspace => 'Vorheriger Arbeitsbereich';
  @override
  String get backupImportWorksheets => 'Arbeitsblätter importieren';
  @override
  String get backupReplaceWorkspace => 'Arbeitsbereich ersetzen';
  @override
  String handwritingInitFailed(String error) => 'Modell konnte nicht initialisiert werden: $error';
  @override
  String get handwritingTermsTitle => 'Nutzungsbedingungen des Modells';
  @override
  String handwritingTermsBody(String model, String terms) => '$model wird unter $terms bereitgestellt. Prüfe die Bedingungen und bestätige vor dem Herunterladen, dass deine Nutzung sie einhält.';
  @override
  String get handwritingAcceptTerms => 'Modellbedingungen akzeptieren';
  @override
  String get handwritingSendTitle => 'Zeichnung an die Cloud senden?';
  @override
  String handwritingSendBody(String model) => 'Deine Zeichnung wird zur Erkennung an $model gesendet. Prüfe den erkannten Ausdruck, bevor du ihn verwendest.';
  @override
  String get handwritingSendAction => 'Zeichnung senden';
  @override
  String get handwritingNotRecognized => 'Diese Zeichnung konnte nicht erkannt werden. Versuche deutlichere Striche oder gib den Ausdruck direkt ein.';
  @override
  String handwritingRecognitionFailed(String error) => 'Erkennung fehlgeschlagen: $error';
  @override
  String get handwritingTitle => 'Mathe schreiben';
  @override
  String get handwritingChooseModel => 'Handschriftmodell wählen';
  @override
  String get handwritingNoModel => 'Kein Handschriftmodell verfügbar. Öffne „Modelle“, um eines einzurichten.';
  @override
  String get handwritingCloudNote => 'Die Cloud-Erkennung sendet deine Zeichnung erst nach Bestätigung.';
  @override
  String get handwritingLocalNote => 'Die Erkennung läuft auf diesem Gerät. Ein nicht zwischengespeichertes Modell muss eventuell heruntergeladen werden.';
  @override
  String get handwritingReviewNote => 'Die Erkennung kann sich irren. Prüfe und bearbeite den Ausdruck, bevor du ihn verwendest.';
  @override
  String get handwritingCanvas => 'Zeichenfläche für Handschrift';
  @override
  String get handwritingModels => 'Modelle';
  @override
  String get handwritingRecognize => 'Erkennen';
  @override
  String get ocrRecognizedExpression => 'Erkannter Ausdruck';
  @override
  String get ocrCamera => 'Kamera';
  @override
  String get ocrEditBeforeInsert => 'Vor dem Einfügen bei Bedarf bearbeiten';
  @override
  String get ocrHideRawOutput => 'Rohausgabe ausblenden';
  @override
  String get ocrShowRawOutput => 'Rohausgabe anzeigen';
  @override
  String get ocrRawOutput => 'Rohausgabe';
  @override
  String get ocrLicenseTermsTitle => 'Lizenzbedingungen';
  @override
  String ocrLicenseTermsBody(String license) => 'Dieses Modell steht unter der Lizenz $license.\n\nMit dem Herunterladen bestätigst du, dass du diese Modellgewichte ausschließlich für nicht-kommerzielle Zwecke verwendest.';
  @override
  String get ocrLicenseAppNotRestricted => 'Die App selbst ist nicht eingeschränkt – dies gilt nur für die Modellgewichte.';
  @override
  String get ocrAcceptDownload => 'Ich stimme zu – herunterladen';
  @override
  String ocrModelDownloaded(String name) => '$name heruntergeladen';
  @override
  String ocrDownloadFailed(String name) => 'Download fehlgeschlagen: $name';
  @override
  String get ocrModelsTitle => 'OCR-Modelle';
  @override
  String get ocrModelsWebTitle => 'OCR-Modelle (Web)';
  @override
  String get ocrWebCacheNote => 'Modelle werden in deinem Browser zwischengespeichert (IndexedDB).';
  @override
  String get ocrAvailableModels => 'Verfügbare Modelle';
  @override
  String get ocrDiskUsageSemantic => 'Speicherbelegung';
  @override
  String ocrDiskUsage(String mb) => 'Speicherbelegung: $mb MB';
  @override
  String get ocrActiveProvider => 'Aktiver Anbieter';
  @override
  String get ocrActive => 'Aktiv';
  @override
  String get ocrInactive => 'Inaktiv';
  @override
  String get ocrTagCloud => 'Cloud';
  @override
  String get ocrTagApiKey => 'API-Schlüssel';
  @override
  String get ocrTagOnDevice => 'auf dem Gerät';
  @override
  String get ocrNoModelActiveSemantic => 'Kein Modell aktiv';
  @override
  String get ocrNoModelActive => 'Kein Modell aktiv – lade unten eines herunter';
  @override
  String get ocrCatPrintedMath => 'Gedruckte Mathematik';
  @override
  String get ocrCatHandwrittenMath => 'Handschriftliche Mathematik';
  @override
  String get ocrCatTextDetection => 'Texterkennung (Erkennung)';
  @override
  String get ocrCatTextRecognition => 'Texterkennung (Lesen)';
  @override
  String get ocrCatLayoutDetection => 'Layout-Erkennung';
  @override
  String get ocrCatVisionLanguage => 'Vision-Sprache';
  @override
  String get ocrQualBestQuality => 'Beste Qualität';
  @override
  String get ocrQualChineseEnglish => 'Chinesisch+Englisch';
  @override
  String get ocrQual91Langs => '91 Sprachen';
  @override
  String get ocrQualRecommended => 'empfohlen';
  @override
  String get ocrQualNonCommercialOptional => 'nicht-kommerziell, optional';
  @override
  String get ocrQualFast1B => 'schnell, 1B';
  @override
  String get ocrDownloaded => 'Heruntergeladen';
  @override
  String get ocrNotDownloaded => 'Nicht heruntergeladen';
  @override
  String get ocrCached => 'Zwischengespeichert';
  @override
  String get ocrNotCached => 'Nicht zwischengespeichert';
  @override
  String get ocrWithdrawLicense => 'Lizenzzustimmung widerrufen';
  @override
  String get ocrReviewLicenseToEnable => 'Lizenz prüfen zum Aktivieren';
  @override
  String get ocrReviewLicense => 'Lizenz prüfen';
  @override
  String get ocrPauseDownload => 'Download pausieren';
  @override
  String get ocrDeleteModel => 'Modell löschen';
  @override
  String get ocrResumeDownload => 'Download fortsetzen';
  @override
  String get ocrDownloadModel => 'Modell herunterladen';
  @override
  String get licenseNonCommercialTitle => 'Nicht-kommerzielle Modelllizenz';
  @override
  String get licenseTermsTitle => 'Lizenzbedingungen des Modells';
  @override
  String get licenseOpen => 'Lizenz öffnen';
  @override
  String get licenseRead => 'Lizenz lesen';
  @override
  String get licenseDecline => 'Ablehnen';
  @override
  String get licenseAccept => 'Ich akzeptiere diese Bedingungen';
  // end i18n sweep 2026-11-20
}
