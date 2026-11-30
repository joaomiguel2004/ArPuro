/// Estado respiratório informado pelo usuário no check-in diário.
enum BreathingStatus {
  optimal('Ótimo'),
  fatigue('Fadiga'),
  cough('Tosse');

  final String label;
  const BreathingStatus(this.label);

  static BreathingStatus fromName(String? name) {
    return BreathingStatus.values.firstWhere(
      (status) => status.name == name,
      orElse: () => BreathingStatus.optimal,
    );
  }
}
