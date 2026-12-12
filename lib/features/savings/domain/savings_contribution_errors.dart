/// A new attempt with a smaller amount or more funds can succeed.
class InsufficientSavingsFunds extends StateError {
  InsufficientSavingsFunds(super.message);
}

/// The supplied contribution ID already identifies a different request.
class SavingsContributionConflict extends StateError {
  SavingsContributionConflict(super.message);
}
