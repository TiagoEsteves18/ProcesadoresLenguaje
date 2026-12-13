PROCESADORES DE LENGUAJES - PRÁCTICA 2
Compilador de ProAlg: tabla de símbolos y código intermedio
Tiago Filipe Esteves Iria y Juan Pablo Jiménez Arenas
==============================================================================

1. QUÉ HACE NUESTRO COMPILADOR
------------------------------

Nuestro compilador lee un programa en ProAlg, comprueba el léxico, la sintaxis y los tipos,
y genera la tabla de símbolos y la tabla de cuádruplas. Las dos tablas se muestran por pantalla y además se guardan en ficheros.
En cuanto encuentra un error, muestra la línea donde está y para la compilación.

1.1. Declaraciones y tabla de símbolos

El compilador reconoce y lleva a la tabla de símbolos estas declaraciones:

  - Variables locales, entre var y fvar.
  - Variables de entrada y de salida, en ent y sal.
  - Constantes globales y locales, entre const y fconst, con su tipo y su valor.
  - Los tipos simples entero, real, booleano, caracter y cadena.
  - Tablas, con tabla[inferior..superior] de tipo. Se guardan con sus límites y se muestran como "Tabla[1..10] de Entero".
    Los límites tienen que ser enteros constantes.
  - Tuplas, con tupla ... ftupla. De cada campo se guarda su nombre, su tipo completo (que puede ser simple, una tabla u otra tupla)
    y su desplazamiento dentro de la tupla. En la tabla se muestran como "Tupla de 4 campos".

Además de lo declarado, en la tabla de símbolos también van:

  - Los literales que aparecen en el código, como constantes sin nombre (por ejemplo "1", "2.500000" o "verdadero").
  - Los temporales que se crean al traducir las expresiones (t0, t1, ...).

Cada símbolo se guarda con su sid, que es lo que usan después las cuádruplas para referirse a él.
Las declaraciones de tipos (tipo ... ftipo) se reconocen, pero no se guardan en la tabla.

1.2. Código intermedio

Hemos hecho la traducción a cuádruplas de:

  - Expresiones aritméticas: +, -, *, /, div, mod, el menos unario y los paréntesis. Cada operación guarda su resultado en un temporal.
  - Expresiones booleanas: y, o, no, los relacionales (<, >, <=, >=, =, <>), los literales verdadero y falso y las variables booleanas.
    Se traducen con saltos y cortando la comprobación si ya se sabe el resultado de la misma, es decir: en "a y b" no se evalúa b si a es falso,
    y en "a o b" no se evalúa b si a es cierto.
  - Asignaciones. Si el valor es numérico se genera una copia (x := y). Si es una expresión booleana se genera x := verdadero, un goto y 
    x := falso, y los saltos de la expresión se rellenan para que lleguen a una u otra.
  - El si con cualquier número de opciones ([]) y anidado dentro de otras instrucciones.
  - El mientras (es decir, iteración con cota de expresión).
  - El para, que inicializa la variable, sale cuando supera el límite y la incrementa en 1 al final de cada vuelta (es decir, iteración
    con cota fija).
  - La entrada y la salida: al principio se genera un input por cada variable de entrada y al final un output por cada variable de salida.
  - La conversión de entero a real: cuando se asigna un entero a una variable real o se opera un entero con un real,
    se genera primero una cuádrupla t := inttoreal x, sin cambiar el tipo que ya tenía en la tabla.
  - El acceso a tablas y tuplas, para leer y para escribir. En cada acceso se calcula la posición dentro de la variable
    y se usa con v[t] := x para escribir y con x := v[t] para leer.
    En una tabla la posición es el índice menos el límite inferior, y en una tupla es el desplazamiento del campo.
    Los accesos se pueden encadenar (por ejemplo p.a.v[i]), y entonces se suman las posiciones de cada paso.

1.3. Comprobación de tipos

  - Las operaciones aritméticas necesitan operandos numéricos. Si uno de los dos es real, el resultado es real.
    La división / da siempre real.
  - <, >, <=, >= e = comparan números. <> compara dos operandos del mismo tipo.
  - y, o, no y las condiciones del si y del mientras necesitan booleanos.
  - En una asignación los tipos tienen que coincidir, salvo real := entero, que se hace con inttoreal. Tampoco se puede asignar a una constante.
  - El índice de una tabla tiene que ser entero, solo se puede indexar una tabla y solo se puede usar el punto con una tupla.
  - En el para, la variable y los dos límites tienen que ser enteros.

1.4. Errores

Detecta los siguientes errores. En todos indica la línea y para la compilación:

  - Error de sintaxis.
  - Carácter no reconocido.
  - Símbolo declarado dos veces.
  - Variable no declarada.
  - Tipos incompatibles, indicando el operador donde falla.
  - Asignación a una constante.
  - Límites de tabla que no son enteros constantes.
  - Errores al acceder a tablas y tuplas (índice que no es entero, campo que no existe...).

1.5. Lo que no está hecho

Las tablas solo pueden tener elementos simples, así que no funcionan las tablas de tuplas ni las tablas de tablas (v[i].a, m[i][j]).
Las tuplas sí pueden tener tablas y otras tuplas dentro.
La gramática también reconoce las acciones y funciones y la instrucción continuar, pero no hemos llegado a generar sus cuádruplas.


2. CARACTERÍSTICAS DEL LÉXICO Y DE LA GRAMÁTICA
-----------------------------------------------

2.1. Léxico (scanner.l)

  - Las palabras reservadas no distinguen mayúsculas de minúsculas: si, SI y Si son lo mismo.
  - Los comentarios {...} se ignoran, pero {Prec: ...} y {Post: ...} son tokens,
    porque la gramática los usa para separar la cabecera del cuerpo del algoritmo.
  - Literales: enteros (123), reales (3.14 o 1e5), caracteres entre comillas dobles ("a"),
    cadenas entre comillas simples ('Enero') y los booleanos verdadero y falso,
    que llegan al parser directamente como literal booleano con su valor.
  - Símbolos compuestos: := (asignación), -> (separa la condición de las instrucciones en el si), [] (separa las opciones del si),
    .. (subrango), <=, >=, <> y e/s.
  - El scanner pasa al parser el valor de los literales y el nombre de los identificadores a través de yylval.

2.2. Gramática (parser.y)

Tomamos la decisión de que las expresiones fueran al estilo de C, así que tenemos una sola regla expresion para todas,
y la prioridad y la asociatividad las resolvemos con %left, %right y %prec. De menos a más prioridad:

    o
    y
    =  <>
    <  >  <=  >=
    +  -
    *  /  div  mod
    no y signos (- y + unarios)
    .  []  ref

Con esto bison no da ningún conflicto.

Toda la información entre reglas se pasa con traducciones ($$), sin usar variables globales para comunicar unas reglas con otras.
Por ejemplo, al declarar una lista de variables, cada regla devuelve la lista de sids que ha insertado en lugar de consultar el 
último símbolo de la tabla.

Para los booleanos usamos listas de saltos (verdaderas y falsas) con makelist, merge, backpatch y la marca M (M.quad),
con los mismos nombres que en las transparencias.
Las variables y los literales booleanos se convierten en "if x = verdadero goto" y "goto" en cuanto aparecen en una expresión.
Lo hicimos así porque, si esperábamos a convertirlos al reducir el y o el o,
en "a y b" el salto de a quedaba detrás del código de b y nunca llegaba a comprobarse.

El si y el mientras siguen el esquema de las transparencias.
Cada instrucción devuelve su lista de saltos pendientes (S.next),
y la secuencia "instrucción ; M instrucciones" la rellena con el principio de la instrucción siguiente.
En el si, la marca N genera el goto del final de cada opción.

Para las tablas y tuplas, cada operando guarda la variable, la posición que llevamos calculada y qué es lo que estamos accediendo,
para saber si después puede venir un punto o un corchete.
El punto va seguido de un identificador porque los campos no están en la tabla de símbolos, se buscan dentro de la tupla.
La posición se calcula entera en cada acceso, aunque salgan cosas como t0 := 1 + 1, ya que simplificarlo le toca al optimizador.

El para lo diseñamos nosotros.
La marca N, al principio, salta a la inicialización, que junto con la comprobación y el incremento va detrás del cuerpo.
Así todo el código de control se genera en la acción final de la regla:

    goto INI            (N)
    ...cuerpo...        (M)
    id := id + 1
    goto COMP
    INI:  id := A
    COMP: if id > B goto <salida>
    goto <cuerpo>


3. CÓMO PROBARLO
----------------

Hace falta gcc, flex y bison. Nosotros lo hemos probado en Ubuntu con WSL.

3.1. Compilar

    make

Genera el ejecutable compilador. No da warnings ni conflictos. Con make clean se borra todo lo generado.

3.2. Probar un programa

    ./compilador programas/correctos/02_orden3_si_anidados.alg

También se le puede pasar el programa por la entrada estándar (./compilador < programa.alg).

Si el programa es correcto sale "Programa OK" y después las dos tablas.
La tabla de símbolos tiene las columnas SID, Nombre, Clase (Variable, Constante o Temporal), Tipo y Valor.
Las cuádruplas van numeradas desde 1 y se escriben de forma legible, por ejemplo:

    4 if a >= b goto 6
    5 goto 21
    8 max := a
    14 t5 := t3 // t4

Si hay un error, sale el mensaje con la línea (por ejemplo, "Error en linea 4: 'z' no esta declarado").

Además, las tablas se guardan en data/<nombre del programa>/, en los ficheros tabla_simbolos_<nombre>.txt y codigo_intermedio_<nombre>.txt.
Si el programa se lee de la entrada estándar, el nombre es stdin.

3.3. Probar todos los ejemplos

    make run_all

Ejecuta uno detrás de otro todos los programas de programas/correctos y programas/errores, con el nombre de cada uno delante,
y comprueba que los de errores fallan de verdad. Si todo va bien, al final sale "Todos los ejemplos dan el resultado esperado".


4. EJEMPLOS
-----------

Los ejemplos están separados en dos carpetas. En programas/correctos están los que tienen que dar "Programa OK":

    01_intercambio.alg          asignaciones simples, entrada y salida
    02_orden3_si_anidados.alg   si con varias opciones y anidados
    03_sumacomb_mientras.alg    mientras con expresiones aritméticas
    04_constantes_para.alg      constantes de todos los tipos, tabla, tupla y para
    05_tipos_correctos.alg      todas las operaciones con tipos válidos
    06_completo.alg             mientras con un para dentro, si anidados, reales, menos unario, y, o y no
    07_aritmeticas.alg          todas las operaciones aritméticas, mezclando enteros y reales (inttoreal)
    08_tablas.alg               escribir y leer un elemento de una tabla
    09_tuplas.alg               tupla con campos simples y una tabla dentro
    10_tuplas_anidadas.alg      tupla dentro de otra tupla, con accesos encadenados como p.a.v[1]

En programas/errores cada programa tiene un error y tiene que parar en él. El nombre del fichero dice cuál es:

    01_suma_entero_y_booleano.alg   tipos incompatibles en '+'
    02_y_con_enteros.alg            tipos incompatibles en 'y'
    03_no_con_entero.alg            tipos incompatibles en 'no'
    04_menor_entre_booleanos.alg    tipos incompatibles en '<'
    05_asignar_real_a_entero.alg    tipos incompatibles en ':='
    06_asignar_a_constante.alg      no se puede asignar a la constante 'MAX'
    07_variable_no_declarada.alg    'z' no esta declarado


5. FICHEROS
-----------

    scanner.l                    analizador léxico (flex)
    parser.y                     gramática y generación de código (bison)
    tablaDeSimbolos.c/.h         tabla de símbolos
    tablaDeCuadruplas.c/.h       tabla de cuádruplas
    literal.c/.h                 literales
    listaIdentificadores.c/.h    listas de identificadores y de sids
    simbolo.h                    tipos de la tabla de símbolos y listas de saltos
    nombresDeTipos.h, nombresDeOperadores.h y tiposDeVariables.h: enumerados auxiliares
    makefile                     compilación (make, make run_all, make clean)
    programas/                   ejemplos correctos y con errores
