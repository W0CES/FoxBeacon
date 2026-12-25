/// Tracks a single audio job and the separate physical-radio TX state.
/// Standby begins only after the audio engine has finished AND the radio has
/// reported an actual TX-to-idle cycle. An idle report before engine completion
/// is insufficient; require a fresh status report afterwards.
class FoxCycleConfirmation {
  bool engineStarted = false;
  bool engineFinished = false;
  bool radioKeyed = false;
  bool radioIdleConfirmed = false;

  bool get complete => engineFinished && radioKeyed && radioIdleConfirmed;

  void engineState(bool transmitting) {
    if (transmitting) {
      engineStarted = true;
      engineFinished = false;
      radioIdleConfirmed = false;
    } else if (engineStarted) {
      engineFinished = true;
    }
  }

  void radioState(bool transmitting) {
    if (transmitting) {
      radioKeyed = true;
      radioIdleConfirmed = false;
    } else if (engineFinished && radioKeyed) {
      radioIdleConfirmed = true;
    }
  }
}
