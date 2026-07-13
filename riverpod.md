Aquí tienes la transcripción completa y estructurada del documento proporcionado:

# Riverpod: Gestión de estado moderna en Flutter

**Desarrollo de aplicaciones móviles con Flutter**

---

## 1. Qué es Riverpod

Riverpod es una librería de gestión de estado y control de dependencias (dependency injection) para Flutter y Dart, creada por Remi Rousselet, el mismo autor de Provider. El nombre es un anagrama de "Provider", y no es casualidad: Riverpod nace explícitamente como una reescritura completa de Provider, diseñada para eliminar sus limitaciones estructurales en lugar de parcharlas.

La diferencia fundamental frente a Provider es arquitectónica: mientras que Provider expone el estado a través de `InheritedWidget` (y por lo tanto depende de la posición de un widget dentro del árbol), Riverpod desacopla por completo la definición del estado del árbol de widgets.

Un "provider" en Riverpod es una variable global de nivel superior, declarada fuera de cualquier clase, que describe cómo construir un valor cuando alguien lo solicita por primera vez.

```dart
// Un provider se declara fuera de cualquier widget
final contadorProvider = StateProvider<int>((ref) => 0);

// No se "monta" en el árbol: simplemente existe como referencia global
// El estado real vive dentro del ProviderContainer

```

### 1.1 Contexto: de Provider a Riverpod

Provider resolvió el problema de propagar datos por el árbol de widgets sin pasar parámetros manualmente por cada constructor, pero heredó las limitaciones propias de `InheritedWidget`: dependencia del `BuildContext`, errores de tipo detectables solo en tiempo de ejecución (`ProviderNotFoundException`), y dificultad para testear lógica de negocio sin un widget montado. Riverpod fue diseñado para resolver cada uno de estos puntos manteniendo una API conceptualmente similar, de forma que la migración desde Provider resulte relativamente natural.

| Aspecto | Provider | Riverpod |
| --- | --- | --- |
| **Ubicación del estado** | Árbol de widgets (`InheritedWidget`)

 | `ProviderContainer` independiente

 |
| **Requiere BuildContext** | Sí, siempre

 | Solo para `ref.watch` en widgets

 |
| **Verificación de tipos** | En tiempo de ejecución

 | En tiempo de compilación

 |
| **Riesgo de ProviderNotFoundException** | Alto

 | Prácticamente eliminado

 |
| **Testeo de lógica de negocio** | Requiere widget o extracción manual

 | Directo, sin necesidad de widgets

 |

> **Nota para clase:** Riverpod no reemplaza los conceptos de Provider, los reubica.
> 
> 

---

## 2. Filosofía de funcionamiento de Riverpod

Riverpod se apoya en un conjunto de principios de diseño que lo diferencian de otros gestores de estado. Entender esta filosofía es más importante que memorizar la API, porque explica el porqué detrás de cada decisión técnica que se revisa en la sección de bases de operación.

### 2.1 El estado vive fuera del árbol de widgets

El árbol de widgets se reconstruye constantemente; no es un lugar confiable para guardar estado que debe persistir entre reconstrucciones. Riverpod almacena el estado real en un `ProviderContainer`, una estructura independiente que sobrevive a las reconstrucciones de la UI. El árbol de widgets solo se suscribe a ese estado, nunca lo posee.

### 2.2 Seguridad en tiempo de compilación

Cada provider tiene un tipo explícito y verificable por el analizador de Dart. Si intentas leer un provider con un tipo incorrecto, o si el provider referenciado no existe, el error aparece al compilar, no cuando un usuario llega a cierta pantalla en producción. Esto es una diferencia deliberada frente al enfoque de Provider, donde muchos errores solo se manifiestan en tiempo de ejecución.

### 2.3 Inmutabilidad como norma

Riverpod promueve que el estado se reemplace por completo en cada actualización, en lugar de mutarse in situ. Esto elimina una clase entera de bugs relacionados con olvidar notificar a los oyentes (el problema típico de `notifyListeners()` en `ChangeNotifier`), porque el propio framework detecta el cambio al reasignar la propiedad `state`.

```dart
// Correcto: se crea una nueva lista (inmutable)
state = [...state, nuevoProducto];

// Evitado por convención: mutar la lista existente
state.add(nuevoProducto); // Riverpod no detectaría este cambio

```

### 2.4 Providers como composición declarativa

Un provider puede depender de otros providers usando `ref` dentro de su propia definición. Esto reemplaza el patrón `ProxyProvider` de Provider (que vimos como una fuente de errores por el orden de declaración en `MultiProvider`) con una composición explícita y verificable: cada provider declara sus propias dependencias directamente en su cuerpo, sin depender del orden en una lista.

```dart
final carritoProvider = NotifierProvider<CarritoNotifier, List<Producto>>(
  CarritoNotifier.new,
);

final totalConDescuentoProvider = Provider<double>((ref) {
  // Este provider DEPENDE de carritoProvider, de forma explícita
  final carrito = ref.watch(carritoProvider);
  return calcularTotal(carrito);
});

```

### 2.5 Testabilidad como prioridad de diseño

Como los providers no dependen de `BuildContext`, se pueden leer y testear usando un `ProviderContainer` creado directamente en un test unitario, sin necesidad de montar ningún widget. Esto separa con claridad la lógica de negocio (testeable de forma aislada) de la capa de presentación (testeada con widget tests).

```dart
test('agregar producto actualiza el carrito', () {
  final container = ProviderContainer();
  container.read(carritoProvider.notifier).agregar(producto);
  expect(container.read(carritoProvider).length, 1);
});

```

---

## 3. Bases de operación de Riverpod

Esta sección cubre los componentes estructurales que hacen posible el funcionamiento de Riverpod: dónde vive el estado, cómo se declara, cómo se consume y cómo se administra su ciclo de vida.

### 3.1 ProviderScope y ProviderContainer

`ProviderScope` es el widget raíz obligatorio de toda aplicación que use Riverpod. Internamente crea un `ProviderContainer`, la estructura que almacena el estado real de todos los providers de la aplicación.

```dart
void main() {
  runApp(
    const ProviderScope(
      child: MyApp(),
    ),
  );
}

```


A diferencia de `MultiProvider`, no es necesario anidar un widget por cada provider. Todos los providers declarados en cualquier archivo del proyecto se registran automáticamente en el `ProviderContainer` la primera vez que algo los solicita.

### 3.2 Tipos de provider

Riverpod ofrece distintos tipos de provider según la naturaleza del estado que se necesita manejar. Elegir el tipo correcto es la decisión de diseño más importante al modelar el estado de una aplicación.

| Tipo | Uso principal | Mutable |
| --- | --- | --- |
| **Provider** | Valores de solo lectura o cálculos derivados

 | No

 |
| **StateProvider** | Estado simple: filtros, toggles, contadores

 | Sí, directo

 |
| **NotifierProvider** | Estado con lógica de negocio compleja

 | Sí, vía métodos

 |
| **FutureProvider** | Datos asíncronos: llamadas a API

 | No (se recalcula)

 |
| **StreamProvider** | Flujos de datos: Firebase, WebSockets

 | No (reactivo)

 |

### 3.3 El objeto ref: watch, read, listen y select

`ref` es el punto de acceso a todos los providers, tanto desde dentro de otros providers como desde widgets (donde se llama `WidgetRef`). Sus cuatro métodos principales tienen comportamientos distintos y no intercambiables.

| Método | Se suscribe | Dónde usarlo |
| --- | --- | --- |
| `ref.watch()` | Sí, reconstruye al cambiar

 | Dentro de `build()` o de otro provider

 |
| `ref.read()` | No

 | Dentro de callbacks (`onPressed`, etc.)

 |
| `ref.listen()` | Sí, pero sin reconstruir la UI

 | Para efectos secundarios (`SnackBar`, navegación)

 |
| `ref.select()` | Sí, solo si el valor seleccionado cambia

 | Para granularidad y evitar reconstrucciones

 |

> **Error común:** Usar `ref.watch()` dentro de un callback como `onPressed` lanza una excepción en tiempo de ejecución. `watch()` solo es válido dentro del método `build()` de un provider o de un `ConsumerWidget`.
> 
> 

### 3.4 ConsumerWidget y ConsumerStatefulWidget

Para que un widget pueda leer providers, debe extender `ConsumerWidget` (equivalente a `StatelessWidget`) o `ConsumerStatefulWidget` (equivalente a `StatefulWidget`). Ambos reciben un parámetro `WidgetRef ref` adicional en su método `build`.

```dart
class PantallaCarrito extends ConsumerWidget {
  const PantallaCarrito({super.key});
  
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final carrito = ref.watch(carritoProvider);
    return Text('${carrito.length} productos');
  }
}

```

### 3.5 Ciclo de vida: autoDispose y keepAlive

Por defecto, un provider generado con la sintaxis moderna (`@riverpod`) se elimina automáticamente del `ProviderContainer` cuando ya no tiene oyentes (`autoDispose`), liberando memoria. Si un estado debe persistir aunque nadie lo esté escuchando temporalmente (por ejemplo, una caché de datos de red), se puede marcar explícitamente para que se mantenga vivo con `ref.keepAlive()`.

```dart
@riverpod
Future<Usuario> usuario(UsuarioRef ref) async {
  // Evita que el provider se elimine al perder oyentes temporalmente
  final link = ref.keepAlive();
  final usuario = await api.obtenerUsuario();
  return usuario;
}

```

### 3.6 Generación de código con riverpod_generator

Para proyectos medianos y grandes, es común usar la anotación `@riverpod` junto con `build_runner`, que genera automáticamente el provider correspondiente a partir de una función o clase, reduciendo el boilerplate y mejorando la inferencia de tipos.

```yaml
dependencies:
  flutter_riverpod: ^2.6.1
  riverpod_annotation: ^2.3.5
dev_dependencies:
  build_runner: 2.4.13
  riverpod_generator: ^2.4.3

```

```bash
// Ejecutar tras cada cambio en providers anotados:
// dart run build_runner watch -d

```

---

## 4. Ejemplos de uso de Riverpod en sus diferentes modalidades

Esta sección presenta un ejemplo funcional por cada tipo de provider, mostrando tanto su declaración como su consumo desde un widget.

### 4.1 Provider - valores de solo lectura

Útil para exponer instancias de servicios, repositorios o valores calculados que no cambian por sí mismos, o que dependen del valor de otros providers.

```dart
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(baseUrl: 'https://api.miapp.com');
});

// Consumo dentro de otro provider
final repositorioProvider = Provider<ProductoRepositorio>((ref) {
  final api = ref.watch(apiClientProvider);
  return ProductoRepositorio(api);
});

```

### 4.2 StateProvider - estado simple y mutable

Adecuado para valores primitivos que cambian por interacción directa del usuario: filtros, toggles, un contador, una selección de pestaña.

```dart
final filtroProvider = StateProvider<String>((ref) => 'todos');

class SelectorFiltro extends ConsumerWidget {
  const SelectorFiltro({super.key});
  
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtro = ref.watch(filtroProvider);
    return DropdownButton<String>(
      value: filtro,
      items: const [
        DropdownMenuItem(value: 'todos', child: Text('Todos')),
        DropdownMenuItem(value: 'activos', child: Text('Activos')),
      ],
      onChanged: (nuevo) => ref.read(filtroProvider.notifier).state = nuevo!,
    );
  }
}

```

### 4.3 NotifierProvider - estado con lógica de negocio

Reemplaza a `ChangeNotifier` cuando el estado requiere métodos con lógica propia, validaciones o transformaciones antes de actualizarse.

```dart
class CarritoNotifier extends Notifier<List<Producto>> {
  @override
  List<Producto> build() => [];
  
  void agregar(Producto producto) {
    state = [...state, producto];
  }
  
  void eliminar(String id) {
    state = state.where((p) => p.id != id).toList();
  }
}

final carritoProvider = NotifierProvider<CarritoNotifier, List<Producto>>(CarritoNotifier.new);

class BotonAgregar extends ConsumerWidget {
  const BotonAgregar({super.key, required this.producto});
  final Producto producto;
  
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ElevatedButton(
      onPressed: () => ref.read(carritoProvider.notifier).agregar(producto),
      child: const Text('Agregar al carrito'),
    );
  }
}

```

### 4.4 FutureProvider - datos asíncronos

Encapsula una llamada asíncrona (típicamente una petición a una API) y expone su resultado como un `AsyncValue`, que modela de forma segura los tres estados posibles: cargando, error y datos disponibles.

```dart
final usuarioProvider = FutureProvider<Usuario>((ref) async {
  final api = ref.watch(apiClientProvider);
  return api.obtenerUsuarioActual();
});

class PerfilUsuario extends ConsumerWidget {
  const PerfilUsuario({super.key});
  
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuarioAsync = ref.watch(usuarioProvider);
    return usuarioAsync.when(
      data: (usuario) => Text('Hola, ${usuario.nombre}'),
      loading: () => const CircularProgressIndicator(),
      error: (err, stack) => Text('Error: $err'),
    );
  }
}

```

### 4.5 StreamProvider - flujos de datos en tiempo real

Ideal para fuentes de datos reactivas como Firestore, WebSockets o cualquier Stream nativo de Dart. Igual que `FutureProvider`, expone el resultado como `AsyncValue`.

```dart
final mensajesProvider = StreamProvider<List<Mensaje>>((ref) {
  final firestore = ref.watch(firestoreProvider);
  return firestore.collection('mensajes').snapshots().map((snap) => snap.docs.map(Mensaje.fromDoc).toList());
});

class ListaMensajes extends ConsumerWidget {
  const ListaMensajes({super.key});
  
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mensajesAsync = ref.watch(mensajesProvider);
    return mensajesAsync.when(
      data: (mensajes) => ListView(
        children: mensajes.map((m) => Text(m.texto)).toList(),
      ),
      loading: () => const CircularProgressIndicator(),
      error: (err, stack) => Text('Error: $err'),
    );
  }
}

```

### 4.6 Modificador family - providers parametrizados

Cuando un provider necesita recibir un argumento externo (por ejemplo, obtener un producto específico por su id), se usa el modificador `.family`, que genera una instancia distinta e independiente del provider por cada valor de parámetro.

```dart
final productoPorIdProvider = FutureProvider.family<Producto, String>((ref, id) async {
  final repo = ref.watch(repositorioProvider);
  return repo.obtenerPorId(id);
});

class DetalleProducto extends ConsumerWidget {
  const DetalleProducto({super.key, required this.id});
  final String id;
  
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productoAsync = ref.watch(productoPorIdProvider(id));
    return productoAsync.when(
      data: (p) => Text(p.nombre),
      loading: () => const CircularProgressIndicator(),
      error: (err, stack) => Text('Error: $err'),
    );
  }
}

```

> **Buena práctica:** Usa `ref.watch(provider.select((valor) => valor.campo))` cuando un widget solo necesita un campo específico de un estado más grande, para evitar reconstrucciones innecesarias, tal como se explicó en la sección de filosofía.
> 
> 

### 4.7 Resumen comparativo de modalidades

| Modalidad | Cuándo usarla | Expone AsyncValue |
| --- | --- | --- |
| **Provider** | Servicios, repositorios, valores derivados

 | No

 |
| **StateProvider** | Estado primitivo y simple

 | No

 |
| **NotifierProvider** | Estado con lógica de negocio

 | No

 |
| **FutureProvider** | Una petición asíncrona puntual

 | Sí

 |
| **StreamProvider** | Datos en tiempo real

 | Sí

 |
| **.family** | Cualquier provider que necesite un parámetro

 | Depende del tipo base

 |

---

## 5. Enfoque moderno de Riverpod

Antes de comparar en detalle el enfoque tradicional y el enfoque moderno de Riverpod, conviene detenerse en este último con calma, ya que es el que el equipo de Riverpod recomienda para proyectos nuevos y el que dominan las guías oficiales actuales. Esta sección funciona como una introducción autocontenida: explica en qué consiste el enfoque moderno, propone una ruta de aprendizaje ordenada, muestra ejemplos comentados paso a paso y cierra con buenas prácticas y un resumen que conviene recordar.

### 5.1 ¿En qué consiste el enfoque moderno?

El enfoque moderno de Riverpod se apoya en la generación de código (code generation) mediante el paquete `riverpod_generator` y la anotación `@riverpod`. En lugar de declarar manualmente cada provider con su tipo genérico completo, el desarrollador escribe una función o una clase anotada, y una herramienta de build (`build_runner`) genera automáticamente, en un archivo `.g.dart`, todo el código repetitivo: la declaración del provider, su tipado y su integración con `ref`.

Esta evolución no cambia la filosofía de Riverpod que se explicó en la sección 2 (estado fuera del árbol de widgets, inmutabilidad, composición declarativa); lo que cambia es quién escribe el código de conexión entre la clase de lógica y el provider. En el enfoque tradicional lo escribe la persona desarrolladora a mano; en el enfoque moderno lo escribe el generador, a partir de una anotación.

El equipo de Riverpod recomienda este enfoque como estándar actual por varias razones concretas: reduce errores de tipado porque el tipo del provider se infiere del tipo de retorno de `build()`, elimina buena parte del código repetitivo que antes había que escribir a mano, aplica `autoDispose` de forma segura por defecto, y facilita el uso del modificador `family` sin tener que escribir manualmente los genéricos del parámetro. En otras palabras: el mismo comportamiento de Riverpod, con menos superficie para cometer errores.

### 5.2 Ruta de aprendizaje

Para dominar el enfoque moderno sin sentirse abrumado, se recomienda avanzar en el siguiente orden. Cada paso da por sentado que el anterior ya se comprende.

* **Paso 1 - Domina primero el enfoque tradicional.** Antes de usar generación de código conviene entender qué es lo que el generador está automatizando: cómo se declara un provider a mano y cómo se conecta con `ref`. Esto evita tratar al generador como una caja negra.


* **Paso 2 - Configura el entorno de generación.** Agrega `riverpod_generator` y `build_runner` como dependencias de desarrollo, y ejecuta `dart run build_runner watch --delete-conflicting-outputs` para que los archivos `.g.dart` se regeneren automáticamente cada vez que guardas.


* **Paso 3 - Convierte un provider sencillo de solo lectura.** Empieza anotando con `@riverpod` una función simple (equivalente a un `Provider` de solo lectura) para ver cómo el generador produce el provider correspondiente y cómo se consume desde un widget con `ref.watch()`.


* **Paso 4 - Convierte un Notifier con lógica de negocio.** Anota una clase que extienda de `_$NombreDeLaClase` (el mixin generado) para manejar estado mutable con métodos propios, tal como se practicó con `NotifierProvider` en la sección 4.3.


* **Paso 5 - Incorpora un AsyncNotifier para datos asíncronos.** Aplica el mismo patrón a un caso que combine una petición asíncrona (una API o una base de datos local) con la posibilidad de mutar ese estado después de cargarlo, usando `AsyncValue.guard` para manejar errores.


* **Paso 6 - Practica el modificador family con generación de código.** Comprueba cómo, al anotar un método `build()` que recibe parámetros, el generador crea automáticamente la versión parametrizada del provider, sin que tengas que escribir el tipado de `family` a mano.



### 5.3 Ejemplos prácticos de aplicación

A continuación se muestran dos ejemplos completos y comentados: un Notifier para estado síncrono con lógica de negocio, y un AsyncNotifier para datos que se cargan de forma asíncrona y que también se pueden actualizar.

**Ejemplo 1 - Notifier con `@riverpod` (contador con lógica de negocio):**

```dart
// contador_provider.dart
// 1) Este archivo declara la parte generada; build_runner la crea por ti.
part 'contador_provider.g.dart';

// 2) La anotación @riverpod le indica al generador que cree un provider
// a partir de esta clase.
@riverpod
class Contador extends _$Contador {
  // 3) build() reemplaza al constructor: define el estado inicial
  // y se ejecuta una sola vez, la primera vez que se observa el provider.
  @override
  int build() {
    return 0;
  }
  
  // 4) Los métodos públicos son la única forma permitida de mutar el estado.
  void incrementar() {
    // 'state' es inmutable: se reemplaza por completo, no se modifica in-place.
    state = state + 1;
  }
  
  void reiniciar() {
    state = 0;
  }
}

```

El widget consume este Notifier exactamente igual que cualquier otro provider de Riverpod:

```dart
// dentro de un ConsumerWidget
final valor = ref.watch(contadorProvider);
ElevatedButton(
  onPressed: () => ref.read(contadorProvider.notifier).incrementar(),
  child: Text('Valor actual: $valor'),
)

```

**Ejemplo 2 - AsyncNotifier con `@riverpod` (perfil de usuario que se puede recargar y editar):**

```dart
// perfil_provider.dart
part 'perfil_provider.g.dart';

@riverpod
class PerfilUsuario extends _$PerfilUsuario {
  // build() puede ser async: Riverpod envuelve el resultado en un
  // AsyncValue<Usuario> automáticamente (loading / data / error).
  @override
  Future<Usuario> build() async {
    final repositorio = ref.read(repositorioUsuarioProvider);
    return repositorio.obtenerPerfil();
  }

  // Para mutar un estado asíncrono desde dentro de la clase,
  // AsyncValue.guard captura errores sin necesidad de try/catch manual.
  Future<void> actualizarNombre(String nuevoNombre) async {
    final repositorio = ref.read(repositorioUsuarioProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => repositorio.actualizarNombre(nuevoNombre),
    );
  }
}

```

En el widget, el patrón `when()` sigue siendo la forma recomendada de manejar los tres estados posibles:

```dart
ref.watch(perfilUsuarioProvider).when(
  data: (usuario) => Text(usuario.nombre),
  loading: () => const CircularProgressIndicator(),
  error: (err, stack) => Text('Error: $err'),
)

```

### 5.4 Buenas prácticas

* **No edites los archivos `.g.dart` a mano.** Son generados automáticamente; cualquier cambio manual se pierde en la siguiente ejecución de `build_runner` y puede ocultar errores reales del código fuente.


* **Mantén corriendo `build_runner watch` durante el desarrollo.** Así detectas de inmediato si una anotación quedó mal escrita, en lugar de descubrirlo horas después con errores de compilación difíciles de rastrear.


* **Nombra las clases pensando en el provider generado.** El generador construye el nombre del provider a partir del nombre de la clase o función anotada (por ejemplo, `Contador` genera `contadorProvider`), así que un buen nombre de clase se traduce directamente en un buen nombre de provider.


* **No mezcles ambos enfoques para la misma responsabilidad.** Es válido tener providers tradicionales y providers generados conviviendo en el mismo proyecto, pero conviene evitar reescribir la misma pieza de estado dos veces con dos enfoques distintos, ya que eso confunde a quien lea el código después.


* **Usa `AsyncValue.guard` en vez de try/catch manual dentro de un AsyncNotifier.** Guard ya asigna correctamente el estado de error y conserva el stack trace, con menos código y menos posibilidad de olvidar un caso.


* **Agrega `.g.dart` al control de versiones solo si el equipo lo acuerda explícitamente.** Algunos equipos prefieren generarlo en cada build (CI incluido) para evitar archivos generados desactualizados en el repositorio; otros prefieren versionarlo para acelerar builds. Cualquiera de las dos opciones es válida, pero debe ser una decisión consciente del equipo, no un accidente.



### 5.5 Gestión de Estados de Pantalla con AsyncValue: El Trío Dinámico

En Dart, una clase sellada (sealed class) es una clase cuyo conjunto de subtipos es cerrado y conocido en tiempo de compilación: nadie fuera de la biblioteca que la declara puede crear nuevos subtipos. Esto permite que el compilador verifique, en un bloque switch o en una expresión de patrones, que se han cubierto absolutamente todos los casos posibles. Si el desarrollador olvida contemplar uno, el análisis estático marca un error, no una advertencia.

Riverpod aprovecha exactamente esta propiedad del lenguaje para modelar el resultado de cualquier operación asíncrona a través de la clase `AsyncValue<T>`. En lugar de que el desarrollador declare manualmente un enum (por ejemplo, `EstadoCarga.cargando`, `EstadoCarga.exito`, `EstadoCarga.error`) y lo combine con variables nulas como `Usuario? usuario` o `String? mensajeError`, `AsyncValue` encapsula ambas cosas —el estado y su información asociada— en un único objeto inmutable y exhaustivo.

Esto elimina de raíz una familia completa de errores muy comunes en aplicaciones Flutter: pantallas que muestran un spinner y un mensaje de error al mismo tiempo, estados "imposibles" donde los datos y el error coexisten porque nadie reseteó la bandera correcta, o simplemente el olvido de manejar alguno de los tres escenarios. Con `AsyncValue`, esos estados incoherentes ni siquiera pueden representarse: el propio sistema de tipos actúa como red de seguridad.

*(Nota: En el documento original se repiten los números de sección "5.2", "5.3", etc. Se transcriben a continuación tal como aparecen)*

### 5.2 Desglose profundo del trío de estados

`AsyncValue<T>` tiene exactamente tres subtipos posibles. Cada uno responde a una pregunta distinta sobre el estado de la operación asíncrona: ¿está en curso?, ¿terminó con éxito?, ¿terminó con un fallo? A continuación se detalla cada uno.

**AsyncLoading - El estado de transición**

* **Qué representa:** El momento en que la operación asíncrona (una petición HTTP, una consulta a una base de datos, una lectura de disco) todavía no ha terminado. Es un estado de transición, no un estado final.


* **Qué contiene:** Por defecto, `AsyncLoading` no almacena datos de negocio. Sin embargo, cuando se dispara un refresh o un reintento sobre un provider que ya tenía datos previos, Riverpod puede conservar ese valor anterior accesible internamente, lo que permite construir experiencias de "pull to refresh" sin parpadeos (ver el patrón `.whenSkipLoadingOnRefresh` o `value` en el objeto).


* **Propósito en la UI:** Señalizar al usuario que algo está sucediendo: un `CircularProgressIndicator`, un shimmer, o —en el caso de un refresco— mantener el contenido anterior visible con una barra de progreso superpuesta.



**AsyncData - El estado de éxito**

* **Qué representa:** La operación asíncrona finalizó correctamente y ya existe un valor utilizable.


* **Qué contiene:** Un campo `value` de tipo `T` con el dato resuelto. El tipado genérico `<T>` es la clave de la seguridad de tipos: si el provider es `FutureProvider<Usuario>`, el compilador garantiza que `value` siempre será un Usuario válido, nunca un dynamic ni un valor nulo sin verificar. Esto habilita el autocompletado y el chequeo estático sobre los datos reales.


* **Propósito en la UI:** Renderizar el contenido definitivo: la lista de productos, el perfil del usuario, el resultado de la búsqueda, etc.



**AsyncError - El estado de fallo**

* **Qué representa:** La operación asíncrona lanzó una excepción o rechazó su Future/Stream antes de completarse.


* **Qué contiene:** Dos campos fundamentales: `error`, que guarda el objeto de la excepción original (por ejemplo, una `DioException` o una `FormatException`), y `stackTrace`, que conserva la traza de la pila en el momento del fallo. Conservar ambos y no solo un mensaje de texto es crucial: el error permite distinguir el tipo de falla (¿fue de red?, ¿de parseo?, ¿de permisos?) para decidir una respuesta específica, y el `stackTrace` es indispensable para depurar en desarrollo o para enviarlo a un servicio de reporte de errores en producción.


* **Propósito en la UI:** Mostrar un mensaje de error comprensible para el usuario y, normalmente, un botón de reintento que vuelva a invocar la operación.



### 5.3 El ciclo de vida y la mutación segura

Cuando una pantalla observa un provider asíncrono, el flujo típico de estados es el siguiente:

* **Paso 1 - Estado inicial.** En cuanto el provider se crea (o se vuelve a escuchar tras un `autoDispose`), Riverpod emite inmediatamente un `AsyncLoading`, salvo que ya exista un valor cacheado.


* **Paso 2 - Ejecución de la operación.** El cuerpo asíncrono del provider (el Future o el Stream) comienza a ejecutarse en segundo plano, sin bloquear la UI.


* **Paso 3 - Resolución.** Cuando la operación finaliza, Riverpod transiciona automáticamente el estado: si terminó con éxito, emite `AsyncData` con el resultado; si lanzó una excepción, emite `AsyncError` con el error y su `stackTrace`.


* **Paso 4 - Nueva mutación.** Si el usuario dispara una acción que modifica el estado (por ejemplo, actualizar un perfil o recargar una lista), un método del Notifier vuelve a poner el provider en `AsyncLoading` antes de repetir el ciclo, notificando a todos los widgets que lo escuchan.



Automatizar estas transiciones a mano —recordar poner isLoading en true, limpiar el error anterior, capturar la excepción con try/catch, volver a poner isLoading en false— es tedioso y propenso a errores. Riverpod resuelve esto con el helper `AsyncValue.guard`, que ejecuta una función asíncrona y traduce automáticamente su resultado (o su excepción) al subtipo de `AsyncValue` correspondiente. El siguiente ejemplo usa un Notifier moderno para actualizar el perfil de un usuario de forma segura:

```dart
@riverpod
class PerfilUsuario extends _$PerfilUsuario {
  @override
  FutureOr<Usuario> build() async {
    // Estado inicial: Riverpod expone AsyncLoading mientras
    // se resuelve este Future y luego AsyncData o AsyncError.
    final api = ref.watch(apiClientProvider);
    return api.obtenerUsuarioActual();
  }
  
  Future<void> actualizarNombre(String nuevoNombre) async {
    // 1. Colocamos el estado en AsyncLoading, conservando el
    // valor anterior para evitar parpadeos en la UI.
    state = const AsyncLoading<Usuario>().copyWithPrevious(state);
    
    // 2. AsyncValue.guard ejecuta la función asíncrona y traduce
    // automáticamente el resultado a AsyncData o AsyncError.
    state = await AsyncValue.guard(() async {
      final api = ref.read(apiClientProvider);
      return api.actualizarNombreUsuario(nuevoNombre);
    });
  }
}

```


Nótese que el desarrollador nunca escribe un try/catch manual ni asigna directamente un booleano de carga: `AsyncValue.guard` se encarga de capturar cualquier excepción y de envolver el resultado en el subtipo correcto de forma automática y segura.

### 5.4 Consumo exhaustivo en la UI: el método .when

Como `AsyncValue` es una clase sellada, Riverpod puede exponer un método `.when()` que obliga, en tiempo de compilación, a proporcionar una función de manejo para cada uno de los tres estados posibles. Si el desarrollador omite alguno de los tres callbacks (loading, error o data), el código simplemente no compila. Esta es una diferencia fundamental frente a comprobar manualmente banderas booleanas o valores nulos, donde el compilador no puede garantizar que se haya contemplado cada caso.

```dart
class PantallaPerfil extends ConsumerWidget {
  const PantallaPerfil({super.key});
  
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfilAsync = ref.watch(perfilUsuarioProvider);
    return perfilAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (error, stackTrace) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("No se pudo cargar el perfil: $error"),
            ElevatedButton(
              onPressed: () => ref.invalidate(perfilUsuarioProvider),
              child: const Text("Reintentar"),
            ),
          ],
        ),
      ),
      data: (usuario) => PerfilWidget(usuario: usuario),
    );
  }
}

```


El método `.when` también acepta variantes útiles en clase: `skipLoadingOnRefresh` (para no mostrar el spinner en refrescos si ya hay datos previos) y `skipLoadingOnReload`, que refinan aún más la experiencia de usuario sin añadir lógica manual adicional.

### 5.5 Ventajas pedagógicas y de UX: resumen para el alumno

Este patrón aporta beneficios concretos que conviene remarcar en clase:

* **Seguridad en tiempo de compilación.** Al ser una clase sellada, el compilador impide olvidar alguno de los tres estados; los errores de "pantalla incompleta" se detectan antes de ejecutar la aplicación, no en producción.


* **Gestión inteligente de pull-to-refresh sin parpadeos.** Gracias a que `AsyncLoading` puede conservar el valor anterior (`copyWithPrevious`), es posible refrescar datos mostrando el contenido previo con un indicador sutil, en lugar de reemplazarlo por un spinner que hace parpadear la pantalla.


* **Código auto-documentado.** Leer `perfilAsync.when(loading: ..., error: ..., data: ...)` comunica de inmediato, sin comentarios adicionales, todos los escenarios que la pantalla contempla —una ventaja pedagógica enorme para quienes están aprendiendo a razonar sobre estados asíncronos.


* **Menos código repetitivo.** `AsyncValue.guard` elimina los bloques try/catch manuales y la sincronización manual de banderas de carga, reduciendo tanto el volumen de código como la superficie de errores.



### 5.6 Conclusión: puntos clave

El enfoque moderno de Riverpod no introduce conceptos nuevos de gestión de estado: aplica generación de código sobre las mismas ideas ya estudiadas (providers, Notifier, AsyncNotifier, family) para reducir el código repetitivo y el margen de error humano. Por eso conviene aprenderlo después de comprender bien el enfoque tradicional, no en lugar de él.

**Resumen clave**

* `@riverpod` + `riverpod_generator` generan automáticamente el código de conexión entre tu clase y el provider; tú solo escribes la lógica.


* `build()` reemplaza al constructor y define el estado inicial (síncrono o asíncrono, según su tipo de retorno).


* Los archivos `.g.dart` nunca se editan a mano: se regeneran con `build_runner`.


* Es el enfoque que el equipo de Riverpod recomienda para proyectos nuevos, pero entender primero el enfoque tradicional facilita mucho su aprendizaje.



---

## 6. Enfoque tradicional y enfoque moderno de Riverpod

Riverpod ha evolucionado desde su primera versión hasta convertirse en dos formas distintas, y coexistentes, de declarar providers. Es importante que quede claro que no se trata de dos librerías diferentes ni de una versión "obsoleta" frente a otra "correcta": ambos enfoques son válidos y siguen soportados oficialmente, pero responden a objetivos distintos de mantenibilidad, verbosidad y automatización. Conocer ambos es indispensable para poder leer proyectos existentes (que casi siempre usan el enfoque tradicional) y para escribir proyectos nuevos siguiendo las recomendaciones actuales del equipo de Riverpod (que favorece el enfoque moderno).

### 6.1 Enfoque tradicional: providers declarados manualmente

El enfoque tradicional consiste en declarar cada provider como una variable global de nivel superior, escribiendo explícitamente su tipo genérico y, cuando corresponde, la clase que contiene la lógica de negocio (`StateNotifier` o, desde Riverpod 2.x, `Notifier`/`AsyncNotifier` usados sin generación de código). No depende de ningún paquete adicional de generación de código ni de un paso de compilación previo: el archivo se ejecuta tal como está escrito.

Este fue el único enfoque disponible durante la primera etapa de Riverpod (versión 1.x), y sigue siendo perfectamente funcional hoy. La lógica de negocio típicamente se separa en una clase que extiende `StateNotifier<T>` (en proyectos más antiguos) o `Notifier<T>` (en proyectos migrados a Riverpod 2.x pero sin generación de código), y el provider se declara aparte, conectando esa clase con su tipo de estado de forma manual.

```dart
// Enfoque tradicional con StateNotifier (Riverpod 1.x / proyectos heredados)
class CarritoNotifier extends StateNotifier<List<Producto>> {
  CarritoNotifier(): super([]);
  
  void agregar(Producto producto) {
    state = [...state, producto];
  }
  
  void eliminar(String id) {
    state = state.where((p) => p.id != id).toList();
  }
}

// El provider se declara aparte, indicando ambos tipos genéricos a mano
final carritoProvider = StateNotifierProvider<CarritoNotifier, List<Producto>>((ref) {
  return CarritoNotifier();
});

```

También es posible usar el enfoque tradicional con la clase `Notifier` moderna, sin recurrir a generación de código, escribiendo el `NotifierProvider` a mano tal como se mostró en la sección de ejemplos:

```dart
// Enfoque tradicional con Notifier, sin generación de código
class ContadorNotifier extends Notifier<int> {
  @override
  int build() => 0;
  
  void incrementar() => state++;
}

final contadorProvider = NotifierProvider<ContadorNotifier, int>(ContadorNotifier.new);

```

Las ventajas y desventajas de este enfoque son consecuencia directa de que todo el código lo escribe el desarrollador, sin intermediarios:

* No requiere configurar `build_runner` ni añadir dependencias de desarrollo adicionales al proyecto.


* El código que se ejecuta es exactamente el código que se escribió: no hay archivos generados (`.g.dart`) que revisar ni recompilar.


* Resulta más fácil de explicar a nivel didáctico, porque cada pieza (la clase de estado y el provider) es visible y explícita, sin "magia" detrás de una anotación.


* Es el enfoque que encontrarás en la mayoría de proyectos y tutoriales publicados antes de 2023, así como en bases de código empresariales que aún no han migrado.


* A cambio, exige más código repetitivo: cada provider requiere escribir manualmente ambos tipos genéricos, decidir explícitamente si aplica `autoDispose` o `family`, y mantener consistencia de nombres entre la clase y el provider sin ayuda del compilador.


* El modificador `autoDispose` debe agregarse manualmente y es fácil olvidarlo, lo que puede derivar en providers que permanecen en memoria más tiempo del necesario.



> **Nota para clase:** El enfoque tradicional no está deprecado. El propio equipo de Riverpod lo mantiene y lo recomienda para proyectos pequeños, scripts de aprendizaje, o cuando el equipo prefiere evitar la dependencia de `build_runner` por razones de infraestructura (por ejemplo, tiempos de compilación en pipelines de integración continua).
> 
> 

### 6.2 Enfoque moderno: generación de código con riverpod_generator

El enfoque moderno, introducido junto con Riverpod 2.x y activamente recomendado en la documentación oficial actual, reemplaza la declaración manual del provider por una anotación (`@riverpod`) sobre una función o una clase. Un paquete de `build_runner` (`riverpod_generator`) analiza ese código anotado y genera automáticamente, en un archivo `.g.dart`, el provider correspondiente con sus tipos, su soporte de `autoDispose` y, si la función recibe parámetros, su variante `family`, sin que el desarrollador tenga que escribir esa parte.

```dart
// Enfoque moderno: la anotación @riverpod genera el provider automáticamente
// archivo: carrito_provider.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'carrito_provider.g.dart';

@riverpod
class Carrito extends _$Carrito {
  @override
  List<Producto> build() => [];
  
  void agregar(Producto producto) {
    state = [...state, producto];
  }
  
  void eliminar(String id) {
    state = state.where((p) => p.id != id).toList();
  }
}
// build_runner genera automáticamente: carritoProvider
// con autoDispose incluido por defecto

```

El mismo patrón aplica a datos asíncronos, incluyendo el manejo automático de `family` cuando la función recibe parámetros adicionales:

```dart
@riverpod
Future<Producto> productoPorId(ProductoPorIdRef ref, String id) async {
  final repo = ref.watch(repositorioProvider);
  return repo.obtenerPorId(id);
}
// Genera automáticamente productoPorIdProvider(id),
// ya combinado con family y autoDispose, sin declarar nada de eso a mano

```

Para que este enfoque funcione, el proyecto necesita ejecutar el generador de código cada vez que se modifica un provider anotado, normalmente dejando un proceso corriendo en segundo plano durante el desarrollo:

```bash
dart run build_runner watch -d

```

Las ventajas y desventajas de este enfoque son, de nuevo, el reflejo de delegar la escritura del provider a una herramienta:

* Reduce drásticamente el código repetitivo: no se escriben a mano los tipos genéricos del provider ni su combinación con `family`/`autoDispose`.


* Genera un tipo de `Ref` específico para cada provider (por ejemplo, `ProductoPorIdRef`), lo que mejora el autocompletado y detecta errores de tipo con mayor precisión.


* `autoDispose` queda activado por defecto, alineado con la recomendación general de evitar fugas de memoria sin que el desarrollador deba recordarlo.


* Es el enfoque documentado como estándar en la guía oficial de Riverpod para proyectos nuevos a partir de la versión 2.


* A cambio, agrega una dependencia de `build_runner` al flujo de trabajo: es necesario tener el proceso watch corriendo, y olvidarlo genera errores de compilación por archivos `.g.dart` desactualizados o inexistentes.


* El código "real" del provider vive parcialmente en un archivo generado que normalmente no se edita a mano, lo cual puede resultar menos transparente para quien recién está aprendiendo el funcionamiento interno de Riverpod.


* En equipos grandes, los archivos `.g.dart` pueden generar conflictos de control de versiones si no se excluyen correctamente o si el generador produce salidas distintas entre máquinas.



### 6.3 Comparación directa y criterio de elección

| Aspecto | Enfoque tradicional | Enfoque moderno (codegen) |
| --- | --- | --- |
| **Dependencias adicionales** | Ninguna

 | `riverpod_generator` + `build_runner`<br> |
| **Declaración del provider** | Manual, con tipos genéricos explícitos

 | Automática, vía anotación `@riverpod`<br> |
| **autoDispose** | Debe agregarse manualmente

 | Activado por defecto

 |
| **family** | Se declara explícitamente con `.family`<br> | Se infiere de los parámetros de la función

 |
| **Paso de compilación previo** | No requerido

 | Requiere `build_runner` en ejecución

 |
| **Transparencia del código** | Todo el código es visible y editable

 | Parte del código vive en archivos `.g.dart`<br> |
| **Curva de aprendizaje inicial** | Más simple de explicar conceptualmente

 | Requiere entender el flujo de generación

 |
| **Recomendación oficial actual** | Válido, especialmente en proyectos pequeños

 | Recomendado para proyectos nuevos de mayor escala

 |

**Criterio práctico para el aula**


Para enseñar los fundamentos de Riverpod, el enfoque tradicional es preferible: los alumnos ven exactamente qué hace cada línea sin la capa adicional del generador de código. Para proyectos finales o de mayor escala, conviene introducir el enfoque moderno, dejando claro que ambos generan, en tiempo de ejecución, el mismo tipo de `ProviderContainer` y el mismo comportamiento reactivo explicado en la sección de bases de operación.