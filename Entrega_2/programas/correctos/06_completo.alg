algoritmo completo;
const
	LIMITE = 100;
fconst;
	ent n: entero; umbral: real; activo: booleano;
	sal pares, impares, suma: entero; media: real; encontrado: booleano;
{Prec: n = N AND N > 0 AND umbral = U}
	var
		i, j, ronda: entero;
		parcial: real;
		seguir: booleano;
	fvar;
	pares := 0;
	impares := 0;
	suma := 0;
	ronda := 1;
	encontrado := falso;
	seguir := activo y n > 0;
	mientras seguir y no encontrado hacer
		para i := 1 hasta n hacer
			si i mod 2 = 0 ->
				pares := pares + 1;
				si i * ronda > LIMITE -> encontrado := verdadero
				[] i * ronda <= LIMITE -> suma := suma + i * ronda
				fsi
			[] i mod 2 <> 0 ->
				impares := impares + 1;
				para j := 1 hasta i div 2 hacer
					suma := suma - j
				fpara
			fsi
		fpara;
		parcial := suma / ronda;
		ronda := ronda + 1;
		seguir := ronda <= 3 o parcial < umbral
	fmientras;
	media := suma / (pares + impares);
	si media < 0.0 -> media := -media
	[] media >= 0.0 -> media := media * 1.0
	fsi;
	encontrado := encontrado o (suma >= LIMITE y no activo)
{Post: pares + impares = N * rondas AND media = |suma| / (pares + impares)}
falgoritmo.
