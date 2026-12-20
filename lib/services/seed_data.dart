import '../models/deck.dart';
import '../models/flashcard.dart';

class SeedData {
  static List<Deck> initialDecks() {
    final now = DateTime.now();
    return [
      Deck(
        id: 'deck_ingles',
        name: 'Inglês do Dia a Dia',
        description: 'Expressões úteis, phrasal verbs e vocabulário natural.',
        emoji: '🌎',
        colorValue: 0xFF5B5CF6,
        tags: const ['idiomas', 'inglês', 'conversação'],
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Deck(
        id: 'deck_prog',
        name: 'Programação & Algoritmos',
        description: 'Conceitos essenciais de ciência da computação e Dart/Flutter.',
        emoji: '💻',
        colorValue: 0xFF10B981,
        tags: const ['tech', 'flutter', 'algoritmos'],
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      Deck(
        id: 'deck_geral',
        name: 'História & Ciência',
        description: 'Curiosidades e conceitos-chave para cultura geral.',
        emoji: '🚀',
        colorValue: 0xFF0EA5E9,
        tags: const ['história', 'ciência', 'enem'],
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }

  static List<Flashcard> initialCards() {
    final now = DateTime.now();
    final past = now.subtract(const Duration(hours: 2));

    return [
      Flashcard(
        id: 'card_ing_1',
        deckId: 'deck_ingles',
        type: CardType.basic,
        front: 'O que significa "to call it a day"?',
        back: 'Encerrar o expediente / parar por hoje.\n\nEx: "Let\'s call it a day and continue tomorrow."',
        tags: const ['idioms', 'trabalho'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Flashcard(
        id: 'card_ing_2',
        deckId: 'deck_ingles',
        type: CardType.cloze,
        front: 'Para dizer "eu estou ansioso por isso", usamos: I am {{c1::looking forward to}} it.',
        back: 'Atenção: depois de "looking forward to" usamos verbo com -ING ou substantivo.',
        tags: const ['phrasal-verbs', 'gramática'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      Flashcard(
        id: 'card_ing_3',
        deckId: 'deck_ingles',
        type: CardType.basic,
        front: 'Qual a diferença entre "borrow" e "lend"?',
        back: '"Borrow" = pegar emprestado (você recebe).\n"Lend" = emprestar para alguém (você entrega).',
        tags: const ['vocabulário'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      Flashcard(
        id: 'card_ing_4',
        deckId: 'deck_ingles',
        type: CardType.cloze,
        front: 'Never {{c1::put off}} until tomorrow what you can do today. (adiar)',
        back: '"Put off" significa adiar/procrastinar algo.',
        tags: const ['phrasal-verbs'],
        dueDate: now.add(const Duration(days: 2)),
        status: CardStatus.review,
        repetitions: 2,
        intervalDays: 6,
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Flashcard(
        id: 'card_prog_1',
        deckId: 'deck_prog',
        type: CardType.basic,
        front: 'Qual é a complexidade de tempo da busca binária?',
        back: 'O(log n) — a cada passo o espaço de busca cai pela metade (exige lista ordenada).',
        tags: const ['algoritmos', 'big-o'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      Flashcard(
        id: 'card_prog_2',
        deckId: 'deck_prog',
        type: CardType.cloze,
        front: 'No algoritmo SM-2, o fator que controla o quão rápido o intervalo cresce se chama {{c1::Ease Factor}}.',
        back: 'Começa geralmente em 2.5 e nunca fica abaixo de 1.3.',
        tags: const ['algoritmos', 'memória'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      Flashcard(
        id: 'card_prog_3',
        deckId: 'deck_prog',
        type: CardType.basic,
        front: 'Qual a diferença entre StatelessWidget e StatefulWidget no Flutter?',
        back: 'StatelessWidget é imutável após criado. StatefulWidget mantém um objeto State capaz de chamar setState() e reconstruir a UI.',
        tags: const ['flutter'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      Flashcard(
        id: 'card_geral_1',
        deckId: 'deck_geral',
        type: CardType.basic,
        front: 'O que é o efeito de espaçamento (Spacing Effect) na neurociência?',
        back: 'A memória de longo prazo fica muito mais forte quando revisamos o conteúdo em intervalos crescentes em vez de estudar tudo de uma vez.',
        tags: const ['ciência', 'aprendizado'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      Flashcard(
        id: 'card_geral_2',
        deckId: 'deck_geral',
        type: CardType.cloze,
        front: 'A velocidade da luz no vácuo é aproximadamente {{c1::300.000 km/s}}.',
        back: 'Valor exato: 299.792.458 metros por segundo.',
        tags: const ['física', 'ciência'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }
}
