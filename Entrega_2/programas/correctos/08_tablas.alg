algoritmo pruebaTabla;
    ent i: entero;
    sal resultado: entero;
{Prec: 3 <= i AND i <= 5}
    var
        v: tabla[3..5] de entero;
    fvar;
    v[i] := 42+i;
    resultado := v[i] -1
{Post: v[i] = 42}
falgoritmo.