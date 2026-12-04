# Italiano e hindi — 2026-12-04

## Alcance y uso

Se añaden italiano (`it-IT`, código `it`) e hindi (`hi-IN`, código `hi`). El
catálogo pasa de nueve a once idiomas. Los nueve identificadores previos,
preferencias, sesiones, prácticas y traducciones guardadas se conservan.

Los selectores compartidos muestran **Italiano** / **Italian · Italiano** según
la interfaz e **Hindi · हिन्दी**. Se pueden elegir como origen o destino en
Conversar, Escuchar, sesiones guardadas, Mis prácticas y Cuentos. Las acciones
de hablar, finalizar y el saludo inicial usan el idioma de cada participante.
El intercambio de idiomas y la selección de modelos conservan su flujo actual.

En Ajustes → Voces se pueden elegir y probar las voces Apple disponibles del
idioma. Una voz `en-IN` corresponde a inglés y no es una voz hindi. Se admiten
variantes italianas como `it-CH` para la lectura, conservando el identificador
de captura `it-IT`. Los colores tienen preferencias independientes, verde para
italiano y naranja para hindi inicialmente; se propagan también a las tarjetas
y a pantalla completa. Restaurar colores no cambia los idiomas seleccionados.

El idioma de los menús sigue siendo inglés o español, independiente del idioma
hablado o de apoyo. Entrenar continúa oculto inicialmente y se habilita en
Ajustes → Aprendizaje de inglés, sin borrar contenido al desactivarlo.

## Textos educativos

- 252 paquetes nuevos: 126 lecciones × italiano/hindi. El total es 1134 paquetes
  externos, más el español incluido en las lecciones. Incluyen títulos,
  objetivos, los 20 párrafos, gramática, expresiones e instrucciones.
- Los 130 verbos incorporan significado y equivalencias para sus formas en
  ambos idiomas; se mantienen el IPA y todas las conjugaciones inglesas.
- Hindi usa escritura devanagari. Las equivalencias de formas verbales pueden
  variar con el contexto, género y número; no son correspondencias palabra por
  palabra entre gramáticas. El sentido sigue el ejemplo inglés de cada verbo.
- Los 2520 audios y sus tiempos siguen en inglés y no se regeneran. No cambia
  el contenido editorial inglés/español de los episodios de Podcasts.

Los paquetes se preparan en desarrollo con la API de OpenAI y la clave local
autorizada por el propietario. Se distribuyen como JSON estáticos: la app no
incluye esa clave ni llama a OpenAI para traducir o reconocer audio de usuarios.
Los avisos de traducción automática, edición manual y confirmaciones existentes
se conservan. La revisión de contenido no constituye certificación lingüística.

## Apple y disponibilidad

El uso de la app continúa con los servicios incorporados de Apple. La
disponibilidad depende del dispositivo, iOS, idioma/pareja y modelos instalados.
La app comprueba la compatibilidad antes de grabar/traducir. No se fuerza una
descarga inexistente ni se introduce reconocimiento remoto como alternativa.
Se conserva el orden SpeechTranscriber → DictationTranscriber → adaptador
antiguo local, resuelto antes de capturar, y el gestor de reservas compartido.

Referencias consultadas el 2026-12-04:

- [Disponibilidad de idiomas de Apple](https://www.apple.com/ios/feature-availability/).
- [SpeechTranscriber y comprobación por dispositivo](https://developer.apple.com/documentation/speech/speechtranscriber).
- [DictationTranscriber: idiomas compatibles](https://developer.apple.com/documentation/speech/dictationtranscriber/supportedlocales).
- [SFSpeechRecognizer: disponibilidad no equivale a reconocimiento local](https://developer.apple.com/documentation/speech/sfspeechrecognizer/supportedlocales()).

## Desarrollo y validación

Para añadir paquetes faltantes sin sobrescribir los existentes:

```sh
python scripts/generate-lesson-support.py --lesson SPK-B1-001 --locales it hi --model gpt-4.1
python scripts/generate-verb-language-support.py --locales it hi
```

El generador de verbos envía formas inglesas reales y el contexto del ejemplo,
en lugar de marcadores como «past of ...». Conserva todas las glosas existentes.

Comprobaciones de entrega: paridad de catálogos de interfaz; 126 lecciones con
2520 audios y 1134 paquetes completos; 130 verbos en once idiomas; conservación
exacta de los recursos y glosas anteriores; referencias de proyecto y diff.
Resultados locales del 2026-12-04: catálogos EN/ES con 1138 claves y permisos
coincidentes; 126 lecciones, 2520 audios (291,6 MiB) y 1134 paquetes completos;
130 verbos, cobertura de los 125 verbos únicos de los Excel y once idiomas.
La auditoría contra `71812e9` confirma 6386 recursos anteriores sin cambios en
sus blobs Git, todas las glosas previas conservadas y ningún cambio de lógica
en el motor de voz. Las referencias, destinos y esquema de Xcode se resuelven.

La revisión de contenido detectó una mezcla de escritura en las nuevas glosas
italianas y se regeneraron exclusivamente esas entradas. Se añadieron controles
de escritura al generador y al validador para impedir que se repita. En hindi
se corrigieron tiempos y sentidos como saber, perder, vestir, quemar y asumir
una tarea. Las sugerencias automáticas se contrastaron con el ejemplo: se
conserva congelar verduras como transitivo y se aceptan pasados italianos
simples o compuestos, sin imponer una correspondencia gramatical inexistente.

XCTest incorpora casos para persistencia y restauración de italiano/hindi,
independencia del idioma de interfaz y de la visibilidad de Entrenar, selección
de voces, serialización/exportación de devanagari y carga de todos los paquetes.
La prueba de reservas recorre ahora todos los idiomas disponibles. Windows no
dispone de Xcode: la ejecución nativa de XCTest requiere Mac. El resultado de
Archive en Xcode Cloud no acredita por sí solo la ejecución de XCTest ni la
disponibilidad final en TestFlight.

Aceptación física pendiente: italiano/hindi en ambos sentidos con inglés y
español; instalación/reintento de modelos; modo avión tras descarga; grabar,
pausar, reanudar, guardar y exportar; voces y colores; texto devanagari con
Dynamic Type y VoiceOver; columnas y pantalla completa; lecciones y verbos.
Repetir una sesión de los idiomas anteriores y comprobar las bibliotecas del
usuario tras actualizar. Las comprobaciones locales no sustituyen esta prueba.
