#ifndef FFF_TIPOS_H
#define FFF_TIPOS_H
#include "nombresDeTipos.h"
#include "tiposDeVariables.h"
#include "literal.h"

#define MAX_SID 50
#define MAX_IND_CUADRUPLA 50
#define MAX_CAMPOS 10

typedef struct listaSID{
    int nodos[MAX_SID];
    int cantidad;
} ListaSID;

typedef struct listaCID{
    int nodos[MAX_IND_CUADRUPLA];
    int cantidad;
} ListaCID;

struct variable;

typedef struct campoTupla{
    char *nombre;
    struct variable *variable;
    int desplazamiento;
} CampoTupla;

typedef struct tupla{
    CampoTupla campos[MAX_CAMPOS];
    int cantidad;
    int tamano;
} Tupla;

typedef struct tablas{
    ListaSID listaSID;
    int limiteInferior;
    int limiteSuperior;
} Tabla;

typedef union infoVariable{
    Tabla tabla;
    Tupla tupla;
} InfoVariable;

typedef enum tiposSimbolo {
    VARIABLE,
    CONSTANTE,
    BOOL,
    TEMPORAL
} TiposSimbolo;

typedef struct saltosBool{
    ListaCID verdaderas;
    ListaCID falsas;
} SaltosBool;

typedef struct opcionSi{
    ListaCID siguientes;
    ListaCID falsas;
} OpcionSi;

typedef int M;

typedef struct variable {
    NombreDeTipoT tipo;
    TipoDeVariable tipoDeVariable;
    InfoVariable info;
} Variable;

typedef LiteralT Constante;

typedef struct operando{
    int sid;
    int desplazamientoSid;
    NombreDeTipoT tipo;
    Variable *variable;
} Operando;

#endif