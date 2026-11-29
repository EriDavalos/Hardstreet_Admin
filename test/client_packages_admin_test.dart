import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:hardstreet_admin/core/api/hs_api.dart';
import 'package:hardstreet_admin/modules/clients/pages/clients_page.dart';

/// Paquete VIGENTE (el que se administra) y uno TERMINADO (solo consulta).
const int _vigenteId = 10;

String _two(int n) => n.toString().padLeft(2, '0');

void _installMockClient({
  required List<Map<String, dynamic>> posts,
  bool secondFinished = true,
}) {
  final now = DateTime.now();
  final agendaDay = DateTime(now.year, now.month, 15, 14, 30);
  // Catálogo vivo del mock: se va llenando cuando el diálogo crea servicios.
  final services = <Map<String, dynamic>>[
    {
      'id': 5,
      'name': 'Cobertura en evento',
      'description': 'Ya está en el paquete',
    },
    {'id': 10, 'name': 'Sesión previa', 'description': 'Ya está en el paquete'},
    {
      'id': 12,
      'name': 'Álbum extra 30x30',
      'description': 'Servicio de último momento',
    },
  ];
  var nextServiceId = 13;

  HsApi.client = MockClient((request) async {
    final headers = {'content-type': 'application/json'};
    final path = request.url.path;

    if (path.endsWith('/api/admin/client-packages')) {
      return http.Response(
        jsonEncode({
          'purchasedPackages': [
            {
              'usersPackageId': 30,
              'id': _vigenteId,
              'name': 'Boda - Premium',
              'subtitle': 'Cobertura premium',
              'description': '',
              'price': 12000,
              'paid': 6000,
              'currency': 'MXN',
              'status': 'En proceso',
              'packageId': 1,
              // Identidad del catálogo (flyer): tier + categoría.
              'tierName': 'Premium',
              'categoryName': 'Boda',
              'agendaCount': 1,
              'services': [
                {
                  'id': 1,
                  'serviceId': 5,
                  'name': 'Cobertura en evento',
                  'description': '',
                  'status': 'Pendiente',
                },
              ],
            },
            {
              'usersPackageId': 29,
              'id': 9,
              'name': 'XV Años - Gold',
              'subtitle': 'Evento anterior',
              'description': '',
              'price': 7500,
              'paid': 7500,
              'currency': 'MXN',
              'status': secondFinished ? 'Terminado' : 'En proceso',
              'packageId': 5,
              'tierName': 'Gold',
              'categoryName': 'XV Años',
              'agendaCount': 0,
              'services': const [],
            },
          ],
          'catalog': [
            {'id': 3, 'name': 'Boda - Basic', 'price': 6500, 'currency': 'MXN'},
          ],
        }),
        200,
        headers: headers,
      );
    }

    if (path.endsWith('/api/admin/agendas')) {
      return http.Response(
        jsonEncode({
          'agendas': [
            {
              'id': 1,
              'purchasedPackageId': _vigenteId,
              'userId': 7,
              'clientName': 'Ana Ruiz',
              'packageName': 'Boda - Premium',
              'serviceId': 5,
              'serviceName': 'Cobertura en evento',
              'eventDate':
                  '${agendaDay.year}-${_two(agendaDay.month)}-${_two(agendaDay.day)}T14:30:00',
              'description': 'Ceremonia en el jardín',
            },
          ],
        }),
        200,
        headers: headers,
      );
    }

    // Catálogo de servicios para el «servicio de último momento».
    if (path.endsWith('/api/services')) {
      return http.Response(
        jsonEncode({'services': services}),
        200,
        headers: headers,
      );
    }

    // Alta de un servicio NUEVO desde el mismo modal.
    if (path.endsWith('/api/admin/services') && request.method == 'POST') {
      final body = (jsonDecode(request.body) as Map).cast<String, dynamic>();
      posts.add(body);
      final item = {
        'id': nextServiceId++,
        'name': (body['name'] ?? '').toString(),
        'description': (body['description'] ?? '').toString(),
      };
      services.add(item);
      return http.Response(
        jsonEncode({'ok': true, 'item': item}),
        201,
        headers: headers,
      );
    }

    if (path.endsWith('/api/admin/package-progress')) {
      if (request.method == 'POST') {
        posts.add((jsonDecode(request.body) as Map).cast<String, dynamic>());
        return http.Response(jsonEncode({'ok': true}), 201, headers: headers);
      }
      final id =
          int.tryParse(
            request.url.queryParameters['purchasedPackageId'] ?? '',
          ) ??
          0;
      final isVigente = id == _vigenteId;
      final doneAt = '${now.year}-${_two(now.month)}-${_two(now.day)}T12:00:00';
      return http.Response(
        jsonEncode({
          'package': {
            'id': id,
            'name': isVigente ? 'Boda - Premium' : 'XV Años - Gold',
            'price': isVigente ? 12000 : 7500,
            'paid': isVigente ? 6000 : 7500,
            'balance': isVigente ? 6000 : 0,
            'status': isVigente || !secondFinished ? 'En proceso' : 'Terminado',
            'statusId': isVigente || !secondFinished ? 2 : 6,
            'finished': !isVigente && secondFinished,
            'finishedAt': isVigente || !secondFinished ? null : doneAt,
          },
          'services': isVigente
              ? [
                  {
                    'id': 1,
                    'serviceId': 5,
                    'name': 'Cobertura en evento',
                    'description': '',
                    'url': 'https://drive.google.com/drive/u/0/boda',
                    'status': 'Pendiente',
                    'statusId': 1,
                    'done': false,
                    'finishedAt': null,
                  },
                  {
                    'id': 2,
                    'serviceId': 10,
                    'name': 'Sesión previa',
                    'description': 'Sesión en el parque',
                    'status': 'Entregado',
                    'statusId': 3,
                    'done': true,
                    'finishedAt': doneAt,
                  },
                ]
              : const [],
          'movements': [
            {
              'id': 5,
              'kind': 'abono',
              'source': 'payment',
              'amount': 6000,
              'description': 'Anticipo',
              'created': doneAt,
            },
            {
              'id': 6,
              'kind': 'inversion',
              'source': 'movement',
              'amount': 800,
              'description': 'Renta de lente',
              'created': doneAt,
            },
          ],
          'movementsAvailable': true,
          // Solo colaboradores y empleados pueden recibir un pago.
          'recipients': [
            {'id': 3, 'name': 'Yusef Ali', 'roleName': 'Colaborador'},
            {'id': 4, 'name': 'Marta Soto', 'roleName': 'Empleado'},
          ],
          'totals': {
            'abonado': 6000,
            'invertido': 800,
            'gastado': 0,
            'pagos': 0,
            'ahorrado': 0,
            'abonoExterno': 0,
            // Disponible = abonado (6000) - gastado (inversión 800).
            'disponible': 5200,
          },
          'canFinish': false,
          'blockers': [
            'Falta terminar 1 servicio del paquete',
            'El pago está incompleto: falta por abonar 6000.00',
          ],
        }),
        200,
        headers: headers,
      );
    }

    return http.Response(jsonEncode({'ok': true}), 200, headers: headers);
  });
}

Future<void> _pumpDialog(
  WidgetTester tester, {
  required List<Map<String, dynamic>> posts,
  Size size = const Size(1250, 940),
  bool openDetail = true,
  bool secondFinished = true,
}) async {
  await tester.binding.setSurfaceSize(size);
  // En pruebas, MediaQuery NO sigue al tamaño de la superficie: hay que
  // declarar la vista para que el modal vea la MISMA ventana que dibuja.
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final previous = HsApi.client;
  _installMockClient(posts: posts, secondFinished: secondFinished);
  addTearDown(() => HsApi.client = previous);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ClientPackagesDialog(
          client: const {'id': 7, 'name': 'Ana', 'lastname': 'Ruiz'},
        ),
      ),
    ),
  );
  await tester.pump(); // client-packages + agendas
  await tester.pump(); // detalle del paquete
  await tester.pump(const Duration(milliseconds: 400));
  if (openDetail) {
    // El modal abre con las TARJETAS de los paquetes: para ver el detalle
    // hay que elegir el paquete vigente (la dinámica pedida).
    await _tap(tester, find.text('Boda - Premium'));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder, warnIfMissed: false);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('ventana ancha: la ficha del paquete a la izquierda y la '
      'administración a la derecha', (tester) async {
    await _pumpDialog(tester, posts: [], size: const Size(1320, 900));

    final cover = tester.getTopLeft(find.text('EN ADMINISTRACIÓN'));
    final tab = tester.getTopLeft(find.text('Servicios'));
    // Las pestañas están a la DERECHA de la ficha…
    expect(tab.dx, greaterThan(cover.dx));
    // …y las acciones de la ficha caen por debajo de la fila de pestañas
    // (dos columnas de verdad, no apiladas).
    expect(
      tester.getTopLeft(find.text('Finalizar paquete')).dy,
      greaterThan(tab.dy),
    );
  });

  testWidgets('ventana angosta: el modal se apila sin desbordarse', (
    tester,
  ) async {
    await _pumpDialog(tester, posts: [], size: const Size(820, 780));

    // Ya no hay columna lateral: la barra de pestañas queda ARRIBA y el
    // contenido debajo (y la etiqueta "Paquetes del cliente" se quitó).
    final tab = tester.getTopLeft(find.text('Servicios'));
    expect(tab.dy, lessThan(320), reason: 'la barra de pestañas va arriba');
    expect(find.text('PAQUETES DEL CLIENTE'), findsNothing);

    // La ficha del paquete es una pestaña más en esta ventana.
    await _tap(tester, find.text('Paquete'));
    expect(find.text('Finalizar paquete'), findsOneWidget);
    // Abonar ya NO vive en la ficha: está en la pestaña Movimientos.
    expect(find.text('Abonar'), findsNothing);
    await _tap(tester, find.text('Movimientos'));
    expect(find.text('Abonar'), findsOneWidget);
    expect(find.text('Registrar movimiento'), findsOneWidget);
  });

  testWidgets('ventana tipo teléfono: los controles se reacomodan sin '
      'desbordar', (tester) async {
    await _pumpDialog(tester, posts: [], size: const Size(430, 760));

    // Nada se sale del modal: el framework falla el test si algo desborda.
    expect(find.text('Servicios'), findsOneWidget);
    expect(find.text('Calendario'), findsOneWidget);
    expect(find.text('Movimientos'), findsOneWidget);
    expect(find.text('MXN \$12,000'), findsOneWidget);
  });

  testWidgets(
    'teléfono: el servicio se EXPANDE y sus acciones van en UNA fila',
    (tester) async {
      await _pumpDialog(tester, posts: [], size: const Size(430, 760));
      await _tap(tester, find.text('Servicios'));

      // Completar es discreto en el celular: botón de IMAGEN (solo el tooltip),
      // sin el texto ni el verde de antes.
      expect(find.byTooltip('Completar servicio'), findsOneWidget);
      expect(find.text('Completar servicio'), findsNothing);

      // Tocar la tarjeta (un servicio PENDIENTE) la despliega: ahí salen sus
      // datos y sus opciones, sin tener que terminarlo primero.
      await _tap(tester, find.text('Cobertura en evento'));
      expect(
        find.text('https://drive.google.com/drive/u/0/boda'),
        findsOneWidget,
      );

      // Las acciones quedan en la MISMA línea y en orden horizontal (en el
      // celular NO se apilan en vertical).
      // El servicio del mock ya trae su liga base: la acción dice "Editar".
      const row = ['Añadir nota', 'Editar enlace', 'Compartir'];
      for (final label in row) {
        expect(find.text(label), findsOneWidget);
      }
      final dy = tester.getCenter(find.text(row.first)).dy;
      for (final label in row.skip(1)) {
        expect(
          tester.getCenter(find.text(label)).dy,
          dy,
          reason: '«$label» comparte la fila de «${row.first}»',
        );
      }
      for (var i = 1; i < row.length; i++) {
        expect(
          tester.getCenter(find.text(row[i])).dx,
          greaterThan(tester.getCenter(find.text(row[i - 1])).dx),
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('justo en el umbral (1024) ya son dos columnas y nada '
      'desborda', (tester) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts, size: const Size(1024, 820));

    expect(
      tester.getTopLeft(find.text('Servicios')).dx,
      greaterThan(tester.getTopLeft(find.text('EN ADMINISTRACIÓN')).dx),
    );
    // Cada pestaña se dibuja sin salirse del modal.
    await _tap(tester, find.text('Calendario'));
    await _tap(tester, find.text('Movimientos'));
    expect(find.text('Abonar'), findsOneWidget);
    expect(find.text('Registrar movimiento'), findsOneWidget);
  });

  testWidgets('el modal muestra el paquete VIGENTE con dinero, servicios y '
      'lo que falta para finalizar', (tester) async {
    await _pumpDialog(tester, posts: []);

    // Ficha del paquete en foco (el vigente): el flyer representativo con
    // precio, más el dinero y el avance.
    expect(find.text('Boda - Premium'), findsWidgets);
    expect(find.text('EN ADMINISTRACIÓN'), findsOneWidget);
    // El estado del paquete vigente, en su distintivo del flyer.
    expect(find.text('En proceso'), findsOneWidget);
    expect(find.text('MXN \$12,000'), findsOneWidget);
    // El flyer lleva el tier y la categoría del catálogo.
    expect(find.text('PREMIUM'), findsOneWidget);
    expect(find.text('BODA'), findsOneWidget);
    expect(find.text('ABONADO'), findsOneWidget);
    expect(find.text('SALDO'), findsOneWidget);
    expect(find.text('PAGADO'), findsOneWidget);
    expect(find.text('MXN \$6,000'), findsWidgets);

    // Progresos y bloqueos de la validación de cierre.
    expect(find.text('Pago'), findsOneWidget);
    expect(find.text('Terminados'), findsOneWidget);
    expect(find.text('Para finalizar el paquete'), findsOneWidget);
    expect(
      find.text('• Falta terminar 1 servicio del paquete'),
      findsOneWidget,
    );
    expect(
      find.text('• El pago está incompleto: falta por abonar 6000.00'),
      findsOneWidget,
    );

    // Con servicios/dinero pendientes, "Finalizar paquete" está DESHABILITADO.
    final finish = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Finalizar paquete'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(
      finish.onPressed,
      isNull,
      reason: 'no se puede finalizar con servicios o pago incompletos',
    );

    // La ficha ya NO tiene botones de "Acciones del paquete": todo vive en
    // las pestañas y solo queda Finalizar (verificado arriba).
    expect(find.text('Acciones del paquete'), findsNothing);
    expect(find.text('Agendas (1)'), findsNothing);
    await _tap(tester, find.text('Movimientos'));
    expect(find.text('Abonar'), findsOneWidget);
    expect(find.text('Registrar movimiento'), findsOneWidget);
  });

  testWidgets('un paquete ABIERTO que no es el vigente también se administra', (
    tester,
  ) async {
    await _pumpDialog(tester, posts: [], secondFinished: false);

    // Se vuelve al selector y se elige el OTRO paquete, que sigue abierto.
    await _tap(tester, find.byTooltip('Todos los paquetes'));
    await _tap(tester, find.text('XV Años - Gold'));

    // No es «solo lectura»: se administra hasta que se finalice.
    expect(find.text('Solo lectura'), findsNothing);
    expect(find.text('Paquete terminado · consulta'), findsNothing);
    expect(find.text('EN ADMINISTRACIÓN'), findsOneWidget);
    expect(find.text('Finalizar paquete'), findsOneWidget);

    // Y sus pestañas de administración están disponibles.
    await _tap(tester, find.text('Movimientos'));
    expect(find.text('Finalizar paquete'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('los paquetes FINALIZADOS se ven como detalle (solo lectura)', (
    tester,
  ) async {
    await _pumpDialog(tester, posts: []);

    // Se vuelve al selector de paquetes (la flecha del encabezado) y se elige
    // el otro paquete del cliente.
    await _tap(tester, find.byTooltip('Todos los paquetes'));
    await _tap(tester, find.text('XV Años - Gold'));

    expect(find.text('Paquete terminado · consulta'), findsOneWidget);
    expect(find.text('Solo lectura'), findsOneWidget);
    // Sin acciones de administración.
    expect(find.text('Abonar'), findsNothing);
    expect(find.text('Movimiento'), findsNothing);
    expect(find.text('Finalizar paquete'), findsNothing);
  });

  testWidgets('completar un servicio registra su cierre con descripción', (
    tester,
  ) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    // Completar es un botón de ICONO en la cabecera (como el del estado).
    await _tap(tester, find.byTooltip('Completar servicio'));
    expect(find.text('Terminar servicio'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Cómo quedó el servicio / observaciones'),
      'Entrega de la galería completa',
    );
    await _tap(tester, find.text('Dar por terminado'));

    final completar = posts
        .where((p) => p['action'] == 'completar-servicio')
        .toList();
    expect(completar, hasLength(1));
    expect(completar.first['serviceId'], 1);
    expect(completar.first['description'], 'Entrega de la galería completa');
  });

  testWidgets('se agrega al paquete un servicio de ÚLTIMO MOMENTO', (
    tester,
  ) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.byKey(const ValueKey('add-package-service')));
    expect(find.text('Agregar servicio al paquete'), findsOneWidget);

    // El catálogo se ve COMPLETO: lo que ya está en el paquete aparece
    // marcado y no se puede duplicar.
    expect(find.byKey(const ValueKey('add-service-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-service-10')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-service-12')), findsOneWidget);
    expect(find.text('Ya incluido'), findsNWidgets(2));

    // Se busca en el catálogo y se agrega el que hace falta.
    await tester.enterText(
      find.byKey(const ValueKey('package-service-search')),
      'extra',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('add-service-12')), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('add-service-12')));

    final agregados = posts
        .where((p) => p['action'] == 'agregar-servicio')
        .toList();
    expect(agregados, hasLength(1));
    expect(agregados.first['purchasedPackageId'], _vigenteId);
    expect(agregados.first['serviceId'], 12);
  });

  testWidgets('un servicio NUEVO se crea y se agrega desde el mismo modal', (
    tester,
  ) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.byKey(const ValueKey('add-package-service')));
    await _tap(tester, find.byKey(const ValueKey('package-service-new')));

    // El alta es el mismo formulario del módulo Servicios.
    expect(find.text('Crear servicio'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre del servicio'),
      'Servicio exprés',
    );
    await _tap(tester, find.text('Crear servicio'));

    // Se crea en el catálogo y se suma al paquete sin salir del modal.
    expect(
      posts.any((p) => p['name'] == 'Servicio exprés'),
      isTrue,
      reason: 'se crea el servicio en el catálogo',
    );
    final agregados = posts
        .where((p) => p['action'] == 'agregar-servicio')
        .toList();
    expect(agregados, hasLength(1));
    expect(agregados.first['serviceId'], 13);
    expect(find.text('Agregar servicio al paquete'), findsNothing);
  });

  testWidgets('un servicio pasa a «En proceso» con sus observaciones', (
    tester,
  ) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    // El estado ya no se esconde en el detalle: es un botón de icono en la
    // cabecera, junto a «Completar».
    await _tap(tester, find.byTooltip('Pendiente · marcar En proceso'));
    expect(find.text('Servicio en proceso'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Observaciones'),
      'Revelado y retoque en curso',
    );
    await _tap(tester, find.text('Guardar y marcar en proceso'));

    final cambio = posts
        .where((p) => p['action'] == 'actualizar-servicio')
        .toList();
    expect(cambio, hasLength(1));
    expect(cambio.first['serviceId'], 1);
    expect(cambio.first['statusId'], 2);
    expect(cambio.first['description'], 'Revelado y retoque en curso');
  });

  testWidgets('la pestaña Calendario lista TARJETAS de los eventos del '
      'paquete (ya no un calendario)', (tester) async {
    await _pumpDialog(tester, posts: []);

    await _tap(tester, find.text('Calendario'));

    // Encabezado + acción de crear y la TARJETA del evento del mock.
    expect(find.text('Eventos agendados'), findsOneWidget);
    expect(find.text('Nueva agenda'), findsOneWidget);
    expect(find.textContaining('Ceremonia en el jardín'), findsOneWidget);
    expect(find.textContaining('Cobertura en evento'), findsWidgets);

    // Ya NO hay rejilla de mes: nada de navegación ni leyenda.
    expect(find.byTooltip('Mes anterior'), findsNothing);
    expect(find.byTooltip('Mes siguiente'), findsNothing);
    expect(find.text('Servicio terminado'), findsNothing);

    // "Nueva agenda" abre el alta (sello: el botón de guardar del formulario).
    await _tap(tester, find.text('Nueva agenda'));
    expect(find.text('Crear agenda'), findsOneWidget);
    await _tap(tester, find.byTooltip('Cerrar').last);
  });

  testWidgets('los movimientos listan abonos e inversiones con totales', (
    tester,
  ) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.text('Movimientos'));

    expect(find.text('Abono'), findsWidgets);
    expect(find.text('Inversión'), findsWidgets);
    expect(find.textContaining('Renta de lente'), findsWidgets);
    expect(find.text('MXN \$800'), findsWidgets);
    expect(find.text('ABONO EXTERNO'), findsOneWidget);
    // El rectángulo de "Abonado" ya no se repite aquí: la ficha lo muestra y
    // esta pestaña enseña el DISPONIBLE (abonado - gastado).
    expect(find.text('DISPONIBLE'), findsOneWidget);
    expect(find.text('AHORRO'), findsOneWidget);
    expect(
      find.text('ABONADO'),
      findsOneWidget,
      reason: 'solo el de la ficha del paquete (columna izquierda)',
    );
    // Abonar vive ahora en esta pestaña (ya no en la ficha).
    expect(find.text('Abonar'), findsOneWidget);

    // Registrar un movimiento del paquete actual.
    await _tap(tester, find.text('Registrar movimiento'));
    expect(find.text('Movimiento del paquete'), findsOneWidget);
    expect(find.text('Abono externo'), findsWidgets);
    expect(find.text('Gasto'), findsWidgets);
    expect(find.text('Ahorro'), findsWidgets);

    // El campo de monto NO debe duplicar el "$" (icono + prefixText).
    final double$ = tester
        .widgetList<TextField>(find.byType(TextField))
        .any((t) => (t.decoration?.prefixText ?? '').contains(r'$'));
    expect(
      double$,
      isFalse,
      reason: 'el signo de dinero solo puede venir del icono',
    );
  });

  testWidgets('un ahorro se captura en un solo campo y calcula el porcentaje', (
    tester,
  ) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.text('Movimientos'));
    await _tap(tester, find.text('Registrar movimiento'));

    // El tipo AHORRO muestra la base del cálculo (disponible = 6000 - 800),
    // que coincide con la tarjeta DISPONIBLE de la pestaña.
    await _tap(tester, find.text('Ahorro'));
    expect(find.text('DISPONIBLE PARA AHORRAR'), findsOneWidget);
    expect(find.text('MXN \$5,200'), findsNWidgets(2));

    // Ya NO hay pestañas "Cantidad / Porcentaje": hay UN monto y un botón
    // opcional que lo calcula a partir del porcentaje.
    expect(find.text('Cantidad'), findsNothing);
    expect(find.text('Porcentaje'), findsNothing);
    expect(find.byKey(const ValueKey('saving-amount')), findsOneWidget);

    await _tap(tester, find.text('Calcular porcentaje'));
    await tester.enterText(find.byKey(const ValueKey('saving-percent')), '10');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('10 % de'), findsOneWidget);

    // El botón escribe 10 % de 5200 = 520 en el campo único.
    await _tap(tester, find.text('Usar monto'));
    final amount = tester.widget<TextField>(
      find.byKey(const ValueKey('saving-amount')),
    );
    expect(amount.controller!.text, '520');
    expect(find.text('10 % aplicado'), findsOneWidget);
    expect(find.text('Se ahorrarán'), findsOneWidget);
    expect(find.text('MXN \$520'), findsOneWidget);

    await _tap(tester, find.text('Registrar'));

    final movs = posts.where((p) => p['action'] == 'movimiento').toList();
    expect(movs, hasLength(1));
    expect(movs.first['kind'], 'ahorro');
    expect(movs.first['amount'], 520);
    expect(movs.first['description'], '10 % del disponible');
  });

  testWidgets('EDITAR un movimiento: precarga sus datos y guarda el cambio '
      '(mientras el paquete no esté finalizado)', (tester) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.text('Movimientos'));

    // Un botón de edición por registro (el paquete vigente se administra).
    expect(find.byTooltip('Editar registro'), findsNWidgets(2));

    // La INVERSIÓN (movimiento propio): llega precargada y deja cambiar el
    // tipo, el monto y el concepto.
    await _tap(tester, find.byTooltip('Editar registro').last);
    expect(find.text('Editar movimiento'), findsOneWidget);
    expect(find.text('Guardar cambios'), findsOneWidget);
    expect(find.text('800'), findsOneWidget); // monto precargado

    await tester.enterText(find.widgetWithText(TextField, 'Monto'), '950');
    await tester.enterText(
      find.widgetWithText(TextField, 'Descripción'),
      'Renta de lente + trípode',
    );
    await _tap(tester, find.text('Guardar cambios'));

    final edits = posts
        .where((p) => p['action'] == 'editar-movimiento')
        .toList();
    expect(edits, hasLength(1));
    expect(edits.first['movementId'], 6);
    expect(edits.first['source'], 'movement');
    expect(edits.first['kind'], 'inversion');
    expect(edits.first['amount'], 950);
    expect(edits.first['description'], 'Renta de lente + trípode');
  });

  testWidgets('EDITAR un ABONO: solo monto y concepto (sin cambiar el tipo)', (
    tester,
  ) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.text('Movimientos'));

    // El primer registro es el abono (vive en la tabla de pagos).
    await _tap(tester, find.byTooltip('Editar registro').first);
    expect(find.text('Editar abono'), findsOneWidget);
    expect(find.textContaining('Este registro es un abono'), findsOneWidget);
    // Sin selector de tipo: el tipo lo define la tabla de pagos.
    expect(find.text('Tipo de movimiento'), findsNothing);

    await tester.enterText(find.widgetWithText(TextField, 'Monto'), '6200');
    await _tap(tester, find.text('Guardar cambios'));

    final edits = posts
        .where((p) => p['action'] == 'editar-movimiento')
        .toList();
    expect(edits, hasLength(1));
    expect(edits.first['movementId'], 5);
    expect(edits.first['source'], 'payment');
    expect(edits.first['amount'], 6200);
    expect(edits.first.containsKey('kind'), isFalse);
  });

  testWidgets('la pestaña Servicios muestra la liga del Drive y permite '
      'editarla', (tester) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    // La tarjeta del servicio se despliega al tocarla (funciona igual con el
    // servicio PENDIENTE: no hace falta completarlo para ver su información).
    await _tap(tester, find.text('Cobertura en evento'));
    // La liga base de su carpeta se ve tal cual, sin terminarlo.
    expect(
      find.text('https://drive.google.com/drive/u/0/boda'),
      findsOneWidget,
    );

    // Estado y «Completar» son DOS botones de icono, juntos en la cabecera y
    // en ese orden (el estado a la izquierda de Completar).
    final estado = find.byTooltip('Pendiente · marcar En proceso');
    final completar = find.byTooltip('Completar servicio');
    expect(estado, findsOneWidget);
    expect(completar, findsOneWidget);
    expect(
      tester.getCenter(estado).dx,
      lessThan(tester.getCenter(completar).dx),
      reason: 'el estado va al lado de Completar, no aparte',
    );
    expect(
      tester.getCenter(estado).dy,
      tester.getCenter(completar).dy,
      reason: 'los dos botones comparten la misma línea',
    );

    // Editar la liga manda la acción al backend con el servicio correcto.
    await _tap(tester, find.text('Editar enlace'));
    expect(find.text('Carpeta del Drive'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'URL base del Drive'),
      'https://drive.google.com/drive/u/0/nuevo',
    );
    await _tap(tester, find.text('Guardar enlace'));

    final urlPosts = posts
        .where((p) => p['action'] == 'actualizar-servicio-url')
        .toList();
    expect(urlPosts, hasLength(1));
    expect(urlPosts.first['serviceId'], 5);
    expect(urlPosts.first['url'], 'https://drive.google.com/drive/u/0/nuevo');
  });

  testWidgets('el administrador abre con TARJETAS de los paquetes y al '
      'tocar una entra al detalle', (tester) async {
    await _pumpDialog(tester, posts: [], openDetail: false);

    // Etapa inicial: solo las tarjetas ("targets"), sin pestañas ni ficha.
    expect(find.text('Boda - Premium'), findsOneWidget);
    expect(find.text('XV Años - Gold'), findsOneWidget);
    expect(find.text('Ver administración'), findsNWidgets(2));
    expect(find.byTooltip('Todos los paquetes'), findsNothing);
    expect(find.text('Servicios'), findsNothing);
    expect(find.text('Finalizar paquete'), findsNothing);

    // Al tocar una tarjeta se pasa al detalle (con la flecha de regreso).
    await _tap(tester, find.text('XV Años - Gold'));
    expect(find.text('Servicios'), findsOneWidget);
    expect(find.byTooltip('Todos los paquetes'), findsOneWidget);
    expect(find.text('Paquete terminado · consulta'), findsOneWidget);

    // La flecha vuelve a las tarjetas.
    await _tap(tester, find.byTooltip('Todos los paquetes'));
    expect(find.byTooltip('Todos los paquetes'), findsNothing);
    expect(find.text('Ver administración'), findsNWidgets(2));
    expect(find.text('Servicios'), findsNothing);
  });

  testWidgets('repartir pago: total precargado con el disponible y reparto '
      'por igual desde el botón', (tester) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.text('Movimientos'));
    expect(find.text('Repartir pago'), findsOneWidget);

    await _tap(tester, find.text('Repartir pago'));
    // Un solo flujo: ya NO hay pestañas de modo.
    expect(find.text('DISPONIBLE PARA REPARTIR'), findsOneWidget);
    expect(find.text('MXN \$5,200'), findsWidgets);
    expect(find.text('1. ¿A QUIÉNES SE LES PAGA?'), findsOneWidget);
    expect(find.text('Partes iguales'), findsNothing);
    expect(find.text('Por numeración'), findsNothing);

    await _tap(tester, find.text('Yusef Ali'));
    await _tap(tester, find.text('Marta Soto'));

    // El total nace con el disponible y el campo no deja pasar el máximo.
    final totalFinder = find.byKey(const ValueKey('split-total'));
    expect(find.text('2. MONTO PARA CADA PERSONA'), findsOneWidget);
    expect(tester.widget<TextField>(totalFinder).controller!.text, '5200');
    await tester.enterText(totalFinder, '6000');
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.widget<TextField>(totalFinder).controller!.text,
      '5200',
      reason: 'el máximo ingresable es el disponible del paquete',
    );

    // El botón reparte el total (el disponible) en partes iguales.
    await _tap(tester, find.text('Repartir en partes iguales'));
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('split-amount-3')))
          .controller!
          .text,
      '2600',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('split-amount-4')))
          .controller!
          .text,
      '2600',
    );
    expect(find.text('Total repartido'), findsOneWidget);
    expect(find.text('Repartes todo el disponible.'), findsOneWidget);

    await _tap(tester, find.text('Repartir'));

    final splits = posts.where((p) => p['action'] == 'repartir-pago').toList();
    expect(splits, hasLength(1));
    expect(splits.first['mode'], 'numeracion');
    final parts = (splits.first['parts'] as List).cast<Map>();
    expect(parts.map((p) => p['userId']), containsAll([3, 4]));
    expect(parts.map((p) => p['amount']), containsAll([2600, 2600]));
  });

  testWidgets('repartir pago por numeración: un monto por persona', (
    tester,
  ) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.text('Movimientos'));
    await _tap(tester, find.text('Repartir pago'));
    await _tap(tester, find.text('Yusef Ali'));
    await _tap(tester, find.text('Marta Soto'));

    await tester.enterText(find.byKey(const ValueKey('split-amount-3')), '300');
    await tester.enterText(find.byKey(const ValueKey('split-amount-4')), '450');
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Total repartido'), findsOneWidget);
    expect(find.text('MXN \$750'), findsWidgets);
    expect(find.text('Quedan MXN \$4,450 disponibles.'), findsOneWidget);

    await _tap(tester, find.text('Repartir'));

    final splits = posts.where((p) => p['action'] == 'repartir-pago').toList();
    expect(splits, hasLength(1));
    expect(splits.first['mode'], 'numeracion');
    final parts = (splits.first['parts'] as List).cast<Map>();
    expect(parts.map((p) => p['userId']), containsAll([3, 4]));
    expect(parts.map((p) => p['amount']), containsAll([300, 450]));
  });

  testWidgets('el reparto no puede superar el disponible del paquete', (
    tester,
  ) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.text('Movimientos'));
    await _tap(tester, find.text('Repartir pago'));
    await _tap(tester, find.text('Yusef Ali'));
    await _tap(tester, find.text('Marta Soto'));

    // Cada monto es válido por separado, pero la suma supera el disponible.
    await tester.enterText(
      find.byKey(const ValueKey('split-amount-3')),
      '3000',
    );
    await tester.enterText(
      find.byKey(const ValueKey('split-amount-4')),
      '3000',
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('Te pasaste por'), findsOneWidget);

    await _tap(tester, find.text('Repartir'));
    expect(find.textContaining('supera el disponible'), findsOneWidget);
    expect(
      posts.where((p) => p['action'] == 'repartir-pago'),
      isEmpty,
      reason: 'no se manda nada si el reparto excede el disponible',
    );
  });

  testWidgets('un movimiento tipo Pago pide el destinatario', (tester) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.text('Movimientos'));
    await _tap(tester, find.text('Registrar movimiento'));
    await _tap(tester, find.byKey(const ValueKey('movement-kind-pago')));

    expect(find.text('¿A QUIÉN SE LE PAGA?'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Monto'), '500');
    await _tap(tester, find.byType(DropdownButtonFormField<int>));
    await _tap(tester, find.text('Yusef Ali · Colaborador').last);
    await _tap(tester, find.text('Registrar'));

    final movs = posts.where((p) => p['action'] == 'movimiento').toList();
    expect(movs, hasLength(1));
    expect(movs.first['kind'], 'pago');
    expect(movs.first['userId'], 3);
  });

  testWidgets('el reparto cabe en el teléfono y muestra el disponible', (
    tester,
  ) async {
    await _pumpDialog(tester, posts: [], size: const Size(430, 760));

    await _tap(tester, find.text('Movimientos'));
    await _tap(tester, find.text('Repartir pago'));
    expect(find.text('DISPONIBLE PARA REPARTIR'), findsOneWidget);

    await _tap(tester, find.text('Yusef Ali'));
    expect(find.byKey(const ValueKey('split-total')), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('2. MONTO PARA CADA PERSONA')).dy,
      greaterThan(
        tester.getTopLeft(find.text('1. ¿A QUIÉNES SE LES PAGA?')).dy,
      ),
      reason: 'en el teléfono las secciones se apilan',
    );
    await _tap(tester, find.text('Repartir en partes iguales'));
    expect(find.text('Repartes todo el disponible.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en escritorio el reparto va en dos columnas', (tester) async {
    final posts = <Map<String, dynamic>>[];
    await _pumpDialog(tester, posts: posts);

    await _tap(tester, find.text('Movimientos'));
    await _tap(tester, find.text('Repartir pago'));
    await _tap(tester, find.text('Yusef Ali'));

    final people = tester.getTopLeft(find.text('1. ¿A QUIÉNES SE LES PAGA?'));
    final amounts = tester.getTopLeft(find.text('2. MONTO PARA CADA PERSONA'));
    expect(amounts.dx, greaterThan(people.dx));
    expect((amounts.dy - people.dy).abs(), lessThan(40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('la calculadora de ahorro cabe en el teléfono', (tester) async {
    await _pumpDialog(tester, posts: [], size: const Size(430, 760));

    await _tap(tester, find.text('Movimientos'));
    await _tap(tester, find.text('Registrar movimiento'));
    await _tap(tester, find.text('Ahorro'));
    await _tap(tester, find.text('Calcular porcentaje'));

    expect(find.byKey(const ValueKey('saving-percent')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
