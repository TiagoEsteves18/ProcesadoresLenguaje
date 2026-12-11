algoritmo tuplasAnidadas;
	ent i: entero;
	sal s: entero;
{Prec: 1 <= i AND i <= 3}
	var
		p: tupla
			x: entero;
			a: tupla
				b: entero;
				v: tabla[1..3] de entero;
			ftupla;
			z: entero;
		ftupla;
	fvar;
	p.a.v[1] := i;
	p.a.b := p.a.v[i] + 1;
	p.z := p.a.b;
	s := p.z
{Post: s = p.a.v[i] + 1}
falgoritmo.
