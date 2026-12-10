algoritmo aritmeticas;
    ent a, b: entero;
    sal r: real;
{Prec: a = A AND b = B}
    var
        u, v, w: entero;
        p, q: real;
    fvar;
    u := a + b;
    v := a - b;
    w := a * b;
    u := a div b;
    v := a mod b;
    p := a / b;
    q := p + 2.5;
    q := a + 2.5;
    q := 2.5 + a;
    q := a - 2.5;
    q := 2.5 - a;
    q := p * 2;
    r := p / 2.5;
    u := -a;
    q := -p;
    u := +a;
    p := a;
    u := a + b * 3 - (a - b) div 2;
    w := (a + b) * (a - b);
    u := -(a + b) * 3;
    v := 7 mod 3;
    w := 10 div 3 + 3;
    q := p + 2;
    q := p - 2;
    q := 2 - p;
    q := p / 2;
    q := 2 / p;
    q := 2 * p
{Post: u, v, w, p, q y r calculados}
falgoritmo.