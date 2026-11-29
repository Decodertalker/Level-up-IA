enum Kind { text, number, single, multi }

class Question {
  const Question(this.id, this.label, this.kind,
      {this.options = const [], this.min = 0, this.max = 0, this.optional = false});
  final String id;
  final String label;
  final Kind kind;
  final List<String> options;
  final double min;
  final double max;
  final bool optional;
}

const questions = <Question>[
  Question('nombre', '¿Cómo te llamas?', Kind.text),
  Question('edad', '¿Cuántos años tienes?', Kind.number, min: 10, max: 100),
  Question('sexo', 'Sexo', Kind.single, options: ['Hombre', 'Mujer']),
  Question('peso', 'Peso en kg', Kind.number, min: 30, max: 300),
  Question('estatura', 'Estatura en cm', Kind.number, min: 100, max: 230),
  Question('objetivos', '¿Cuáles son tus objetivos?', Kind.multi, options: [
    'Definir el cuerpo', 'Mejorar alimentación', 'Mejorar salud',
    'Ganar músculo', 'Más resistencia'
  ]),
  Question('nivel', 'Experiencia haciendo ejercicio', Kind.single,
      options: ['Principiante', 'Intermedio', 'Avanzado']),
  Question('lugar', '¿Dónde entrenas?', Kind.multi,
      options: ['Gym', 'Casa', 'Aire libre']),
  Question('equipo', '¿Qué equipo tienes disponible?', Kind.multi, options: [
    'Gym completo', 'Mancuernas', 'Barra y discos', 'Bandas', 'Ninguno'
  ]),
  Question('dias', 'Días por semana para entrenar', Kind.number, min: 1, max: 7),
  Question('minutos', 'Minutos por sesión', Kind.number, min: 10, max: 240),
  Question('lesiones', 'Lesiones o dolores (opcional)', Kind.text, optional: true),
  Question('condiciones', 'Enfermedades o condiciones médicas (opcional)', Kind.text, optional: true),
  Question('alergias', 'Alergias o alimentos que no comes (opcional)', Kind.text, optional: true),
  Question('comidas', '¿Cuántas comidas haces al día?', Kind.number, min: 1, max: 8),
  Question('musica', '¿Qué música te motiva? (géneros o artistas)', Kind.text, optional: true),
  Question('playlist', 'Nombre de tu playlist de gym (opcional)', Kind.text, optional: true),
];
