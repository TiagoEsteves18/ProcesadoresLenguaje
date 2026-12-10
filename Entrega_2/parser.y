%{
    #include <stdio.h>
	#include <stdlib.h>
	#include <string.h>
	#include <sys/stat.h>
	#include <errno.h>

	#include "nombresDeTipos.h"
	#include "nombresDeOperadores.h"
	#include "literal.h"
	#include "tablaDeSimbolos.h"
	#include "listaIdentificadores.h"
	#include "tablaDeCuadruplas.h"

	int yylex(); // Usamos la funcion que se crea gracias a flex
	void yyerror(char *); // Definicion de la funcion yyerror
	extern FILE* yyin; // Usamos la varible de Flex en la que viene la entrada
	TablaDeSimbolos ts; //Es donde guardaremos los simbolos
	TablaDeCuadruplas tc; //Es donde guardaremos las cuadruplas 

	#define YYDEBUG 1 //Permite activar el modo Debugg de Bison
	#define CARPETA_SALIDA "data"

	NombreDeTipoT tipoAritmetico(int sid1, int sid2) {
		if (tipoDeSimbolo(&ts, sid1) == REAL || tipoDeSimbolo(&ts, sid2) == REAL) {
			return REAL;
		}
		return ENTERO;
	}

	int esNumerico(int sid) {
		NombreDeTipoT t = tipoDeSimbolo(&ts, sid);
		return t == ENTERO || t == REAL;
	}

	void errorDeTipos(char *operador) {
		extern int yylineno;
		printf("Error en linea %d: tipos incompatibles en '%s'\n", yylineno, operador);
		exit(1);
	}

	int sonComparables(int sid1, int sid2){
		if (esNumerico(sid1) && esNumerico(sid2)) {
			return 1;
		}
		return tipoDeSimbolo(&ts, sid1) == tipoDeSimbolo(&ts, sid2); 
	}

	int esAsignable(int destino, int origen) {
		NombreDeTipoT td = tipoDeSimbolo(&ts, destino);
		NombreDeTipoT to = tipoDeSimbolo(&ts, origen);		
		return td == to || (td == REAL && to == ENTERO);
	}

	void nombreBase(const char *ruta, char *base, size_t tam) {
		const char *inicio = strrchr(ruta, '/');
		inicio = (inicio == NULL) ? ruta : inicio + 1;
		snprintf(base, tam, "%s", inicio);
		char *punto = strrchr(base, '.');
		if (punto != NULL) {
			*punto = '\0';
		}
	}

	int creaCarpetaSalida(const char *base, char *carpeta, size_t tam) {
		if (mkdir(CARPETA_SALIDA, 0755) != 0 && errno != EEXIST) {
			return -1;
		}
		snprintf(carpeta, tam, CARPETA_SALIDA "/%s", base);
		if (mkdir(carpeta, 0755) != 0 && errno != EEXIST) {
			return -1;
		}
		return 0;
	}

	FILE *abreFicheroSalida(const char *carpeta, const char *prefijo, const char *base) {
		char ruta[512];
		snprintf(ruta, sizeof(ruta), "%s/%s_%s.txt", carpeta, prefijo, base);
		return fopen(ruta, "w");
	}



	ListaCID  makelist(int cid){
		ListaCID lista;
		lista.nodos[0] = cid;
		lista.cantidad = 1;
		return lista;
	}

	void backpatch(ListaCID lista[], int destino) {
		for (int i = 0; i < lista->cantidad; i++) {
			tc.cuadruplas[lista->nodos[i]].resultado = destino;
		}
	}
	ListaCID  merge(ListaCID lista1[], ListaCID lista2[]){
		if (lista1->cantidad + lista2->cantidad > MAX_IND_CUADRUPLA) {
        	printf("Demasiados saltos pendientes\n");
        	exit(1);
    	}
		for (int i = 0; i < lista2->cantidad; i++) {
			lista1->nodos[lista1->cantidad] = lista2->nodos[i];
			lista1->cantidad++;
		}
		return *lista1;
	}

	/*Funcion que ayuda con las comparaciones de no o e y no se hacerlo sin esto*/
	static SaltosBool auxiliarSaltos(ExpresionTr expr, char *operador) {
		if (expr.tieneBool) {
			return expr.Bool;
		}
		if (tipoDeSimbolo(&ts, expr.sid) != BOOLEANO) {
			errorDeTipos(operador);
		}
		int verdadero = insertarLiteralTS(&ts, nuevoLiteralBooleano(VERDADERO));
		SaltosBool saltos;
		saltos.verdaderas = makelist(gen(&tc, "if=", expr.sid, verdadero, VACIO));
		saltos.falsas = makelist(gen(&tc, "goto", VACIO, VACIO, VACIO));
		return saltos;
	}

	static ListaCID siguientesOGoto(ListaCID siguientes) {
		if (siguientes.cantidad > 0) {
			return siguientes;
		}
		return makelist(gen(&tc, "goto", VACIO, VACIO, VACIO));
	}

	static void saltaA(ListaCID siguientes, int M) {
		if (siguientes.cantidad > 0) {
			backpatch(&siguientes, M);
		}
		else{
			gen(&tc, "goto", VACIO, VACIO, M);
		}
	}

	static ExpresionTr expresionDesdeSID(int sid) {
		if (sid < 0) {
			exit(1);
		}

		ExpresionTr expr;
		expr.sid = sid;
		expr.tieneBool = false;
		expr.Bool.verdaderas.cantidad = 0;
		expr.Bool.falsas.cantidad = 0;

		if (tipoDeSimbolo(&ts, sid) == BOOLEANO) {
			expr.Bool = auxiliarSaltos(expr, "booleano");
			expr.tieneBool = true;
		}

		return expr;
	}
	static void conversionIntToReal(int t[2]) {
		if (tipoDeSimbolo(&ts, t[0]) == REAL && tipoDeSimbolo(&ts, t[1]) == ENTERO) {
			int covertido = nuevoTemporal(&ts, REAL);
			gen(&tc, "inttoreal", t[1], VACIO, covertido);
			t[1] = covertido;
		}
		else if (tipoDeSimbolo(&ts, t[0]) == ENTERO && tipoDeSimbolo(&ts, t[1]) == REAL) {
			int covertido = nuevoTemporal(&ts, REAL);
			gen(&tc, "inttoreal", t[0], VACIO, covertido);
			t[0] = covertido;
		}
	}

	int tamanoDeVariable(Variable *v) {
		if (v->tipoDeVariable == TABLA) {
			return v->info.tabla.limiteSuperior - v->info.tabla.limiteInferior + 1;
		}
		if (v->tipoDeVariable == TUPLA) {
			return v->info.tupla.tamano;
		}
		return 1;
	}

	/* Suma al desplazamiento que ya llevaba un acceso el sid de un nuevo desplazamiento */
	int sumaDesplazamiento(int anterior, int nuevo) {
		if (anterior == VACIO) {
			return nuevo;
		}
		int suma = nuevoTemporal(&ts, ENTERO);
		gen(&tc, "+", anterior, nuevo, suma);
		return suma;
	}
%}

/* ====================================================
   1. DECLARACIONES DE BISON (Tokens y Tipos)
   ==================================================== */
%union{
	char* cadena;
	ValorCelda valorCelda;
	NombreDeTipoT tipo;
	LiteralT literal;
	NombreDeOperador operador;
	int entero;
	ListaIdentificadores listaIds;
	ListaSID listaSID;
	Variable variable;
	SaltosBool saltos;
	M M;
	ExpresionTr expresion;
	ListaCID listaCID;
	OpcionSi opcion;
	Operando operando;
	Tupla tupla;
}

%type <literal> literal
%type <variable> d_tipo
%type <tipo> tipo_base
%type <listaIds> lista_id
%type <listaSID> lista_d_var linea_de_var cabecera_alg decl_sal decl_ent_sal
%type <expresion> expresion 
%type <entero> expresion_t 
%type <operando> operando
%type <M> M
%type <saltos> condicion
%type <listaCID> N lista_opciones bloque_alg bloque instrucciones instruccion alternativa iteracion it_cota_exp it_cota_fija
%type <tupla> lista_campos
//%type <opcion> opcion opciones

%token letraTK
%token cifraTK
%token <cadena> identificadorTK
 
%token comentarioTK 
%token comentarioPreTK	
%token comentarioPostTK	
 
%token <literal> literalEnteroTK 
%token <literal> literalRealTK  
%token <literal> literalCaracterTK  
%token <literal> literalCadenaTK
%token <literal> literalBooleanoTK

%token algoritmoTK 
%token falgoritmoTK 
%token siTK 
%token fsiTK 
%token verdaderoTK
%token falsoTK 
%token entradaTK 
%token salidaTK
%token enteroTK
%token inicioVariablesTK
%token finVariablesTK
%token inicioConstantesTK
%token finalConstantesTK
%token inicioMientrasTK
%token finMientrasTK
%token accionTK
%token faccionTK
%token funcionTK
%token ffuncionTK
%token devTK
%token entradaSalidaTK
%token inicioTipoTK
%token finTipoTK
%token tuplaTK
%token ftuplaTK
%token tablaTK
%token deTK
%token refTK
%token realTK
%token booleanoTK
%token caracterTK
%token cadenaTK
%token paraTK 
%token fparaTK
%token hastaTK
%token hacerTK
%token continuarTK
%token <operador> divEnteraTK
%token <operador> modTK
%token <operador> yTK
%token <operador> oTK
%token <operador> noTK

%token asignacionTK 
%token entoncesTK 
%token <operador> menorIgualTK 
%token <operador> mayorIgualTK 
%token <operador> distintoTK 
%token <operador> igualTK 
%token <operador> menorTK 
%token <operador> mayorTK 
%token <operador> masTK 
%token <operador> menosTK 
%token <operador> porTK 
%token <operador> divisionTK 
%token puntoYComaTK 
%token comaTK 
%token puntoTK 
%token dosPuntosTK 
%token parentesisAbreTK 
%token parentesisCierraTK 
%token corcheteAbreTK
%token corcheteCierraTK
%token dobleComillaTK
%token comillaSimpleTK
%token subrangoTK
%token sinoSiTK

/* Ordenes de menos prioritario al más prioritario */

/* and y or tienen ascociatividad por la izquierda */
%left oTK
%left yTK

/* Los operadores relacionales no son asociatovios */
%left igualTK distintoTK
%left menorTK mayorTK menorIgualTK mayorIgualTK

/* Los operadores + y - son asociatovios por la izquierda */
%left masTK menosTK

/* Los operadores *, /, // y % son asociatovios por la izquierda */
%left porTK divisionTK modTK divEnteraTK

/* El símbolo de negativo o positivo, es decir, -a o +a, y la negación de booleano es ascociativio por la derecha*/
%right noTK SIGNAL

/* El acceso a las partes de una variable tiene ascociatividad por la izquierda. v.[i] */
%left puntoTK corcheteAbreTK refTK

%%
/* ====================================================
   2. REGLAS GRAMATICALES
   ==================================================== */

desc_algoritmo: algoritmoTK identificadorTK puntoYComaTK cabecera_alg bloque_alg falgoritmoTK puntoTK {
	backpatch(&$5, tc.siguiente);
	for (int i = 0; i < $4.cantidad; i++) {
    	gen(&tc, "output", VACIO, VACIO, $4.nodos[i]);
	}
	printf("\n\t-------------\n\t|Programa OK|\n\t-------------\n\n");
};
cabecera_alg: decl_globales decl_a_f decl_ent_sal comentarioPreTK {
	$$ = $3;
};
bloque_alg: bloque comentarioPostTK {
	$$ = $1;
};
decl_globales: 
	declaracion_tipo decl_globales {

	}
	| declaracion_const decl_globales {

	}	
    | /*empty*/	{

	}
	;
decl_a_f:
	accion_d decl_a_f	{

	}
	| funcion_d decl_a_f	{

	}
    | /*empty*/{

	}
	;
bloque: declaraciones instrucciones	{
	$$ = $2;
};
declaraciones:
	declaracion_tipo declaraciones		{

	}
	| declaracion_const declaraciones	{

	}
    | declaracion_var declaraciones		{

	}
    | /*empty*/	{

	}
	;

declaracion_tipo: inicioTipoTK lista_d_tipo finTipoTK puntoYComaTK	{

};
declaracion_const: inicioConstantesTK lista_d_cte finalConstantesTK puntoYComaTK	{

};
declaracion_var: inicioVariablesTK lista_d_var finVariablesTK puntoYComaTK	{

};

lista_d_tipo:
      identificadorTK igualTK d_tipo puntoYComaTK lista_d_tipo	{

	  }
    | /*empty*/	{

	}
    ;

literal:
	literalCadenaTK		{
		$$ = $1;
	}
	| literalCaracterTK	{
		$$ = $1;
	}
	| literalEnteroTK	{
		$$ = $1;
	}
	| literalRealTK		{
		$$ = $1;
	}
	| literalBooleanoTK	{
		$$ = $1;
	}
	;

tipo_base: 
	enteroTK { 
		$$ = ENTERO;
	} 
  	| realTK { 
		$$ = REAL;
	} 
	| booleanoTK { 
		$$ = BOOLEANO;
	} 
	| caracterTK { 
		$$ = CARACTER;
	} 
	| cadenaTK { 
		$$ = CADENA;
	} ;

d_tipo:
    tuplaTK lista_campos ftuplaTK			{
		$$.tipo = DESCONOCIDO;
		$$.tipoDeVariable = TUPLA;
		$$.info.tupla = $2;
		$$.info.tupla.tamano = 0;
		for (int i = $2.cantidad - 1; i >= 0; i--) {
			$$.info.tupla.campos[i].desplazamiento = $$.info.tupla.tamano;
			$$.info.tupla.tamano += tamanoDeVariable($2.campos[i].variable);
		}
	}
    | tablaTK corcheteAbreTK expresion_t subrangoTK expresion_t corcheteCierraTK deTK d_tipo {
		$$.tipo = $8.tipo;
		$$.tipoDeVariable = TABLA;

		// Los limites deben ser enteros
		if (!valorEnteroDeSimbolo(&ts, $3, &$$.info.tabla.limiteInferior) || !valorEnteroDeSimbolo(&ts, $5, &$$.info.tabla.limiteSuperior)) {
			yyerror("los limites de una tabla deben ser enteros constantes");
			YYABORT;
		}
	}
	| identificadorTK						{
		$$.tipo = DESCONOCIDO;
		$$.tipoDeVariable = SIMPLE;
	}
	| expresion_t subrangoTK expresion_t	{
		$$.tipo = ts.celdas[$1].valorCelda.constante.tipoDelValor;
		$$.tipoDeVariable = SIMPLE;
	}
	| refTK d_tipo							{
		$$ = $2;
	}
	| tipo_base								{
		$$.tipo = $1;
		$$.tipoDeVariable = SIMPLE;
	}
    ;

expresion_t: 
	expresion			{
		$$ = $1.sid;
	}
	| literalCaracterTK {
		$$ = insertarLiteralTS(&ts, $1);
	}
	;

lista_campos:
	identificadorTK dosPuntosTK d_tipo puntoYComaTK lista_campos	{
		CampoTupla campo;
		campo.nombre = $1;
		campo.variable = malloc(sizeof(Variable));
		*campo.variable = $3;
		campo.desplazamiento = 0;
		insertarTupla(&$5, campo);
		$$ = $5;
	}
	| /*empty*/ {
		Tupla tupla;
		tupla.cantidad = 0;
		tupla.tamano = 0;
		$$ = tupla;
	}
	;

lista_d_cte: 
	identificadorTK igualTK literal puntoYComaTK lista_d_cte	{
		ValorCelda valorCelda;
		valorCelda.constante = $3;
		//PREGUNTAR: ¿Hace falta que paremos ejecucion si se repite la variable en la entrada y en la salida? Ejemplo, programa 1
		if (insertarConstanteTS(&ts, $1, valorCelda) == -1) {
			YYABORT;
		}
	}
	| /*empty*/	{

	}
	;

lista_d_var:
	linea_de_var lista_d_var  {
		$$ = $1;
		for (int i = 0; i < $2.cantidad; i++) {
            $$ = anadirSID($$, $2.nodos[i]);
        }
	}  
	| /*empty*/	{
		$$ = nuevaListaSID();
	}
	;

linea_de_var: lista_id dosPuntosTK d_tipo puntoYComaTK {
	ListaSID listaSID = nuevaListaSID();
	for (int i = $1.cantidad - 1; i >= 0; i--) {
		//PREGUNTAR: ¿Hace falta que paremos ejecucion si se repite la variable en la entrada y en la salida? Ejemplo, programa 1
    	int sid = insertarVariableTS(&ts, $1.nodos[i], $3);
    	if (sid == -1) {
			YYABORT;
		}
    	listaSID = anadirSID(listaSID, sid);
	}
	$$ = listaSID;
};

lista_id:
	identificadorTK comaTK lista_id		{
		$$ = anadirIdentificador($3, $1);
	}
	| identificadorTK 					{
		$$ = nuevaListaIdentificadores($1);
	}
	;

decl_ent_sal:
	decl_ent				{
		$$ = nuevaListaSID();
	}
	| decl_ent decl_sal		{
		$$ = $2;
	}
	| decl_sal				{
		$$ = $1;
	};

decl_ent: entradaTK lista_d_var {
	for (int i = 0; i<$2.cantidad; i++)
		gen(&tc, "input", VACIO, VACIO, $2.nodos[i]);
};
decl_sal: salidaTK lista_d_var {
	$$ = $2;
};
M: /*empty*/			   {
		$$ = tc.siguiente;
	};

expresion:
	expresion masTK expresion							{
		if ($1.tieneBool || $3.tieneBool || !esNumerico($1.sid) || !esNumerico($3.sid)) {
			errorDeTipos("+");
		}
		int t[2];
		t[0] = $1.sid;
		t[1] = $3.sid;
		conversionIntToReal(t);
		$$.sid = nuevoTemporal(&ts, tipoAritmetico($1.sid, $3.sid));
		gen(&tc, "+", t[0], t[1], $$.sid);
		$$.tieneBool = false;
	}
	| expresion menosTK expresion						{
        if ($1.tieneBool || $3.tieneBool || !esNumerico($1.sid) || !esNumerico($3.sid)) {
			errorDeTipos("-");
		}
		int t[2];
		t[0] = $1.sid;
		t[1] = $3.sid;
		conversionIntToReal(t);
		$$.sid = nuevoTemporal(&ts, tipoAritmetico($1.sid, $3.sid));
		gen(&tc, "-", t[0], t[1], $$.sid);
		$$.tieneBool = false;
	}
	| expresion porTK expresion							{
		if ($1.tieneBool || $3.tieneBool || !esNumerico($1.sid) || !esNumerico($3.sid)) {
			errorDeTipos("*");
		}
		int t[2];
		t[0] = $1.sid;
		t[1] = $3.sid;
		conversionIntToReal(t);
		$$.sid = nuevoTemporal(&ts, tipoAritmetico($1.sid, $3.sid));
		gen(&tc, "*", t[0], t[1], $$.sid);
		$$.tieneBool = false;
	}
	| expresion divisionTK expresion					{
		if ($1.tieneBool || $3.tieneBool || !esNumerico($1.sid) || !esNumerico($3.sid)) {
			errorDeTipos("/");
		}
		int t[2];
		t[0] = $1.sid;
		t[1] = $3.sid;
		if(tipoDeSimbolo(&ts, t[0]) == ENTERO){
			int covertido = nuevoTemporal(&ts, REAL);
			gen(&tc, "inttoreal", t[0], VACIO, covertido);
			t[0] = covertido;
		}if(tipoDeSimbolo(&ts, t[1]) == ENTERO){
			int covertido = nuevoTemporal(&ts, REAL);
			gen(&tc, "inttoreal", t[1], VACIO, covertido);
			t[1] = covertido;
		}
		$$.sid = nuevoTemporal(&ts, REAL);
		gen(&tc, "/", t[0], t[1], $$.sid);
		$$.tieneBool = false;
	}
	| expresion modTK expresion							{
		if ($1.tieneBool || $3.tieneBool || tipoDeSimbolo(&ts, $1.sid) != ENTERO || tipoDeSimbolo(&ts, $3.sid) != ENTERO) {
			errorDeTipos("%");
		}
		$$.sid = nuevoTemporal(&ts, ENTERO);
		gen(&tc, "%", $1.sid, $3.sid, $$.sid);
		$$.tieneBool = false;
	}
	| expresion divEnteraTK expresion					{
		if ($1.tieneBool || $3.tieneBool || tipoDeSimbolo(&ts, $1.sid) != ENTERO || tipoDeSimbolo(&ts, $3.sid) != ENTERO) { 
			errorDeTipos("//");
		}
		$$.sid = nuevoTemporal(&ts, ENTERO);
		gen(&tc, "//", $1.sid, $3.sid, $$.sid);
		$$.tieneBool = false;
	}
	| literalEnteroTK									{
		$$.sid = insertarLiteralTS(&ts, $1);
		$$.tieneBool = false;
	}
	| literalRealTK										{
		$$.sid = insertarLiteralTS(&ts, $1);
		$$.tieneBool = false;
	}
	| menosTK expresion	%prec SIGNAL					{
		if ($2.tieneBool || !esNumerico($2.sid)) {
			errorDeTipos("- unit");
		}
		$$.sid = nuevoTemporal(&ts, tipoDeSimbolo(&ts, $2.sid));
		gen(&tc, "-u", $2.sid, VACIO, $$.sid);
		$$.tieneBool = false;
	}
	| masTK expresion %prec SIGNAL					{
		if ($2.tieneBool || !esNumerico($2.sid)) {
			errorDeTipos("+ unit");
		}
		$$.sid = nuevoTemporal(&ts, tipoDeSimbolo(&ts, $2.sid));
		gen(&tc, "+u", $2.sid, VACIO, $$.sid);
		$$.tieneBool = false;
	}
	| expresion yTK M expresion					{
		SaltosBool izquierda = auxiliarSaltos($1, "y");
		SaltosBool derecha   = auxiliarSaltos($4, "y");
		$$.tieneBool = true;
		backpatch(&izquierda.verdaderas, $3);
		$$.Bool.falsas = merge(&izquierda.falsas, &derecha.falsas);
		$$.Bool.verdaderas = derecha.verdaderas;
		$$.sid = VACIO;
	} 
	| expresion oTK M expresion 				{
		SaltosBool izquierda = auxiliarSaltos($1, "o");
		SaltosBool derecha   = auxiliarSaltos($4, "o");
		$$.tieneBool = true;
		backpatch(&izquierda.falsas, $3);
		$$.Bool.verdaderas = merge(&izquierda.verdaderas, &derecha.verdaderas);
		$$.Bool.falsas = derecha.falsas;
		$$.sid = VACIO;
	}
	| noTK expresion 									{
		SaltosBool operando = auxiliarSaltos($2, "no");
		$$.tieneBool = true;
		$$.Bool.verdaderas = operando.falsas;
		$$.Bool.falsas = operando.verdaderas;
		$$.sid = VACIO;
	}
	| literalBooleanoTK									{
		$$ = expresionDesdeSID(insertarLiteralTS(&ts, $1));
	}
	| funcion_ll										{
		$$.tieneBool = false;
	}
	| operando 											{
		int sid = $1.sid;
		if ($1.desplazamientoSid != VACIO) {
			sid = nuevoTemporal(&ts, $1.tipo);
			gen(&tc, "=[]", $1.sid, $1.desplazamientoSid, sid);
		}
		$$ = expresionDesdeSID(sid);
	}
	| expresion menorTK expresion						{
		if ($1.tieneBool || $3.tieneBool || !esNumerico($1.sid) || !esNumerico($3.sid)) {
			errorDeTipos("<");
		}
		$$.tieneBool = true;
		$$.Bool.verdaderas = makelist(gen(&tc, "if<", $1.sid, $3.sid, VACIO));
		$$.Bool.falsas = makelist(gen(&tc, "goto", VACIO, VACIO, VACIO));
		$$.sid = VACIO;

	}
	| expresion mayorTK expresion						{
		if ($1.tieneBool || $3.tieneBool || !esNumerico($1.sid) || !esNumerico($3.sid)) {
			errorDeTipos(">");
		}

		$$.tieneBool = true;
		$$.Bool.verdaderas = makelist(gen(&tc, "if>", $1.sid, $3.sid, VACIO));
		$$.Bool.falsas = makelist(gen(&tc, "goto", VACIO, VACIO, VACIO));
		$$.sid = VACIO;
	}
	| expresion menorIgualTK expresion					{
		if ($1.tieneBool || $3.tieneBool || !esNumerico($1.sid) || !esNumerico($3.sid)) {
			errorDeTipos("<=");
		}

		$$.tieneBool = true;
		$$.Bool.verdaderas = makelist(gen(&tc, "if<=", $1.sid, $3.sid, VACIO));
		$$.Bool.falsas = makelist(gen(&tc, "goto", VACIO, VACIO, VACIO));
		$$.sid = VACIO;
	}
	| expresion mayorIgualTK expresion					{
		if ($1.tieneBool || $3.tieneBool || !esNumerico($1.sid) || !esNumerico($3.sid)) {
			errorDeTipos(">=");
		}

		$$.tieneBool = true;
		$$.Bool.verdaderas = makelist(gen(&tc, "if>=", $1.sid, $3.sid, VACIO));
		$$.Bool.falsas = makelist(gen(&tc, "goto", VACIO, VACIO, VACIO));
		$$.sid = VACIO;
	}
	| expresion igualTK expresion						{
		if ($1.tieneBool) {
			backpatch(&$1.Bool.verdaderas,  tc.siguiente);
			backpatch(&$1.Bool.falsas,  tc.siguiente);
		}
		if ($3.tieneBool) {
			backpatch(&$3.Bool.verdaderas,  tc.siguiente);
			backpatch(&$3.Bool.falsas,  tc.siguiente);
		}
		if (sonComparables($1.sid, $3.sid) == 0) {
			errorDeTipos("=");
		}

		$$.tieneBool = true;
		$$.Bool.verdaderas = makelist(gen(&tc, "if=", $1.sid, $3.sid, VACIO));
		$$.Bool.falsas = makelist(gen(&tc, "goto", VACIO, VACIO, VACIO));
		$$.sid = VACIO;
	}
	| expresion distintoTK expresion					{
		if ($1.tieneBool) {
			backpatch(&$1.Bool.verdaderas,  tc.siguiente);
			backpatch(&$1.Bool.falsas,  tc.siguiente);
		}
		if ($3.tieneBool) {
			backpatch(&$3.Bool.verdaderas,  tc.siguiente);
			backpatch(&$3.Bool.falsas,  tc.siguiente);
		}
		if (sonComparables($1.sid, $3.sid) == 0) {
			errorDeTipos("<>");
		}

		$$.sid = VACIO;
		$$.tieneBool = true;
		$$.Bool.verdaderas = makelist(gen(&tc, "if<>", $1.sid, $3.sid, VACIO));
		$$.Bool.falsas = makelist(gen(&tc, "goto", VACIO, VACIO, VACIO));
	}
	| parentesisAbreTK expresion parentesisCierraTK		{
		$$ = $2;
	}
	;

operando:
	identificadorTK											{
		$$.sid = buscarSimbolo(&ts, $1);
		if ($$.sid == -1) {
			extern int yylineno;
			printf("Error en linea %d: '%s' no esta declarado\n", yylineno, $1);
			YYABORT;
		}
		$$.desplazamientoSid = VACIO;
		$$.tipo = tipoDeSimbolo(&ts, $$.sid);
		if (ts.celdas[$$.sid].tipoSimbolo == CONSTANTE) {
			$$.variable = NULL;
		}
		else {
			$$.variable = &ts.celdas[$$.sid].valorCelda.variable;
		}
	}
	| operando puntoTK identificadorTK						{
		if ($1.variable == NULL || $1.variable->tipoDeVariable != TUPLA) {
			yyerror("solo se puede acceder con '.' a los campos de una tupla");
			YYABORT;
		}
		Tupla *tupla = &$1.variable->info.tupla;
		int i = 0;
		while (i < tupla->cantidad && strcmp(tupla->campos[i].nombre, $3) != 0) {
			i++;
		}
		if (i == tupla->cantidad) {
			extern int yylineno;
			printf("Error en linea %d: la tupla no tiene el campo '%s'\n", yylineno, $3);
			YYABORT;
		}
		CampoTupla *campo = &tupla->campos[i];
		int desplazamientoCampo = insertarLiteralTS(&ts, nuevoLiteralEntero(campo->desplazamiento));

		$$ = $1;
		$$.desplazamientoSid = sumaDesplazamiento($1.desplazamientoSid, desplazamientoCampo);
		$$.variable = campo->variable;
		$$.tipo = campo->variable->tipo;
	}
	| operando corcheteAbreTK expresion corcheteCierraTK	{
		if ($1.variable == NULL || $1.variable->tipoDeVariable != TABLA) {
			yyerror("el operando indexado debe ser una tabla");
			YYABORT;
		}
		if ($3.tieneBool || $3.sid == VACIO || tipoDeSimbolo(&ts, $3.sid) != ENTERO) {
			yyerror("el indice debe ser entero");
			YYABORT;
		}

		Variable *tabla = $1.variable;
		int limite = insertarLiteralTS(&ts, nuevoLiteralEntero(tabla->info.tabla.limiteInferior));

		int desplazamiento = nuevoTemporal(&ts, ENTERO);
		gen(&tc, "-", $3.sid, limite, desplazamiento);

		$$ = $1;
		$$.desplazamientoSid = sumaDesplazamiento($1.desplazamientoSid, desplazamiento);
		$$.variable = NULL;
		$$.tipo = tabla->tipo;
	}
	| operando refTK										{
		$$ = $1;
	}
	;

instrucciones:
	instruccion puntoYComaTK M instrucciones	{
		backpatch(&$1, $3);
		$$ = $4;
	}
	| instruccion							{
		$$ = $1;
	}
	;

instruccion:
	continuarTK		{
		$$.cantidad = 0;
	}
	| asignacion	{
		$$.cantidad = 0;
	}
	| alternativa	{
		$$ = $1;
	}
	| iteracion		{
		$$ = $1;
	}
	| accion_ll		{
		$$.cantidad = 0;
	}
	;

asignacion:
	operando asignacionTK expresion	{
		if (ts.celdas[$1.sid].tipoSimbolo == CONSTANTE) {
			extern int yylineno;
			printf("Error en linea %d: no se puede asignar a la constante '%s'\n", yylineno, ts.celdas[$1.sid].nombre);
			exit(1);
		}
		if ($3.tieneBool) {
			int sidVerdadero = insertarLiteralTS(&ts, nuevoLiteralBooleano(VERDADERO));
			int sidFalso = insertarLiteralTS(&ts, nuevoLiteralBooleano(FALSO));

			if ($1.tipo != BOOLEANO) {
				errorDeTipos(":=");
			}
			backpatch(&$3.Bool.verdaderas, tc.siguiente);
			if ($1.desplazamientoSid != VACIO) {
				gen(&tc, "[]=", sidVerdadero, $1.desplazamientoSid, $1.sid);
			}
			else {
				gen(&tc, ":=", sidVerdadero, VACIO, $1.sid);
			}
			gen(&tc, "goto", VACIO, VACIO, tc.siguiente + 2);

			backpatch(&$3.Bool.falsas, tc.siguiente);
			if ($1.desplazamientoSid != VACIO) {
				gen(&tc, "[]=", sidFalso, $1.desplazamientoSid, $1.sid);
			}
			else {
				gen(&tc, ":=", sidFalso, VACIO, $1.sid);
			}
		}else if($1.desplazamientoSid != VACIO){
			int t = $3.sid;
			int convertido;
			if ($1.tipo != tipoDeSimbolo(&ts, $3.sid)) {
        		if ($1.tipo != REAL ||  tipoDeSimbolo(&ts, $3.sid) != ENTERO){
            		errorDeTipos(":=");
				}
				int convertido = nuevoTemporal(&ts, REAL);
				gen(&tc, "inttoreal", t, VACIO, convertido);
				t = convertido;
    		}

    		gen(&tc, "[]=", t, $1.desplazamientoSid, $1.sid);
		}else {
			if (!esAsignable($1.sid, $3.sid)) {
				errorDeTipos(":=");
			}
			if(tipoDeSimbolo(&ts, $1.sid) == REAL && tipoDeSimbolo(&ts, $3.sid) == ENTERO){
				gen(&tc, "inttoreal", $3.sid, VACIO, $1.sid);
			}else{
				gen(&tc, ":=", $3.sid, VACIO, $1.sid);
			}
		}
	}
	;

// Dividir la lógica del if en alternativa, opciones y opcion 
// para poder hacerlo como en las diapos

alternativa:		
	siTK condicion entoncesTK M instrucciones N M lista_opciones fsiTK	{
		backpatch(&$2.verdaderas, $4);
		backpatch(&$2.falsas, $7);
		$$ = merge(&$6,&$5);
		ListaCID siguientes = siguientesOGoto($8);
		$$ = merge(&siguientes,&$$);
	}
	;

lista_opciones:
	sinoSiTK condicion entoncesTK M instrucciones N M lista_opciones	{
		backpatch(&$2.verdaderas, $4);
		backpatch(&$2.falsas, $7);
		$$ = merge(&$6,&$5);
		ListaCID siguientes = siguientesOGoto($8);
		$$ = merge(&siguientes,&$$);
	}
	| /*empty*/	{
		$$.cantidad = 0;
	}
	;

condicion:
	expresion	{
		$$ = auxiliarSaltos($1, "condicion");
	}
	;

N: /*empty*/	{
	$$ = makelist(gen(&tc, "goto", VACIO, VACIO, VACIO));
}
;

iteracion:
	it_cota_fija	{
		$$ = $1;
	}
	| it_cota_exp	{
		$$ = $1;
	}
	;

it_cota_exp:
	inicioMientrasTK M condicion hacerTK M instrucciones finMientrasTK	{
		backpatch(&$3.verdaderas, $5);
		saltaA($6, $2); 
		$$ = $3.falsas;
	}
	;

it_cota_fija:
	paraTK identificadorTK asignacionTK expresion hastaTK expresion N hacerTK M instrucciones fparaTK	{
		int id = buscarSimbolo(&ts, $2);
		if (id == -1) {
			extern int yylineno;
			printf("Error en linea %d: '%s' no esta declarado\n", yylineno, $2);
			YYABORT;
		}
		if (ts.celdas[id].tipoSimbolo != VARIABLE || $4.tieneBool || $6.tieneBool || tipoDeSimbolo(&ts, id) != ENTERO || tipoDeSimbolo(&ts, $4.sid) != ENTERO || tipoDeSimbolo(&ts, $6.sid) != ENTERO) {
			errorDeTipos("para");
		}
		backpatch(&$10, tc.siguiente);
		int uno = insertarLiteralTS(&ts, nuevoLiteralEntero(1));
		gen(&tc, "+", id, uno, id);
		gen(&tc, "goto", VACIO, VACIO, tc.siguiente+2);
		gen(&tc, ":=", $4.sid ,VACIO, id);
		backpatch(&$7, tc.siguiente-1);
		$$ = makelist(tc.siguiente);
		gen(&tc, "if>", id , $6.sid, VACIO);
		gen(&tc, "goto", VACIO, VACIO, $9);

	}
	;

accion_d:
	accionTK a_cabecera bloque faccionTK	{

	}
	;

funcion_d:
	funcionTK f_cabecera bloque devTK expresion ffuncionTK	{

	}
	;

a_cabecera:
	identificadorTK parentesisAbreTK d_par_form parentesisCierraTK puntoYComaTK	{

	}
	;

f_cabecera:
	identificadorTK parentesisAbreTK lista_d_var parentesisCierraTK devTK d_tipo puntoYComaTK	{

	}
	;

d_par_form:
	d_p_form puntoYComaTK d_par_form	{

	}
	| /*empty*/	{

	}
	;

d_p_form:
	entradaTK lista_id dosPuntosTK d_tipo			{

	}
	| salidaTK lista_id dosPuntosTK d_tipo			{

	}
	| entradaSalidaTK lista_id dosPuntosTK d_tipo	{

	}
	;

accion_ll:
	identificadorTK parentesisAbreTK l_ll parentesisCierraTK	{

	}
	;

funcion_ll:
	identificadorTK parentesisAbreTK l_ll parentesisCierraTK	{

	}
	;

l_ll:
	expresion comaTK l_ll	{

	}
	| expresion				{

	}
	;

%%
/* ====================================================
   3. CÓDIGO C ADICIONAL (Funciones auxiliares y main)
   ==================================================== */
int main(int argc, char **argv){
	#if defined YYDEBUG
	yydebug=0;
	#endif
	++argv, --argc;
	char *ruta = (argc > 0) ? argv[0] : "stdin";
	if (argc > 0) {
		yyin = fopen(argv[0], "r");
		if (yyin == NULL) {
			perror(ruta);
			return EXIT_FAILURE;
		}
	}
	else {
		yyin = stdin;
	}
	ts = nuevaTablaDeSimbolos();
	tc = nuevaTablaDeCuadruplas();
	int resultado = yyparse();

	/* Pantalla */
	imprimeTablaDeSimbolos(stdout, ts);
	escribeCodigoIntermedio(stdout, tc, ts);

	/* Ficheros */
	char base[256], carpeta[300];
	nombreBase(ruta, base, sizeof(base));
	if (creaCarpetaSalida(base, carpeta, sizeof(carpeta)) == 0) {
		FILE *f = abreFicheroSalida(carpeta, "tabla_simbolos", base);
		if (f != NULL) {
			imprimeTablaDeSimbolos(f, ts);
			fclose(f);
		}
		f = abreFicheroSalida(carpeta, "codigo_intermedio", base);
		if (f != NULL) {
			escribeCodigoIntermedio(f, tc, ts);
			fclose(f);
		}
	} 
	else {
		printf("No se ha podido crear la carpeta %s\n", CARPETA_SALIDA);
	}
	return resultado;		
}

void yyerror(char * s){
	extern int yylineno;
	printf("\tBISON: ERROR en linea %d, %s\n", yylineno, s);
}
