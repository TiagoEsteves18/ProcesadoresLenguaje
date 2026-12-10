algoritmo pruebaTuplas;
	ent i: entero; x: real;
	sal total: real;
{Prec: 1 <= i AND i <= 3}
	var
		p: tupla
			a: entero;
			r: real;
			v: tabla[1..3] de entero;
			ok: booleano;
		ftupla;
	fvar;
	p.a := i * 2;
	p.r := x;
	p.v[i] := p.a + 1;
	p.ok := p.a > 3;
	total := p.r + p.v[i]
{Post: total = x + 2 * i + 1}
falgoritmo.