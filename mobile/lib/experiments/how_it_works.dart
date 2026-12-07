/// One part of the experiment screen (a readout, an arrow, a graph) and
/// how the app works it out, in words a student can follow.
class HowItWorks {
  const HowItWorks(this.title, this.text);
  final String title, text;
}

/// How every experiment measures, before anything specific to one.
const measuringNotes = [
  HowItWorks(
    'Turning pixels into metres',
    'The camera only sees pixels. During setup you lay a line along a ruler '
        'of known length, so the app learns how many pixels make one metre. '
        'Every distance, speed and force is converted with that scale, so '
        'the ruler has to be the same distance from the camera as the '
        'object, or every number comes out too big or too small.',
  ),
  HowItWorks(
    'Following the object',
    'Up to 30 times a second, the app sends a camera frame to the backend '
        'with the time it was taken. The backend finds the object you '
        'marked and reports where its centre is. Those positions, each with '
        'a time, are the only thing actually measured. Everything else is '
        'worked out from them.',
  ),
  HowItWorks(
    'Velocity and acceleration',
    'Velocity is the change in position divided by the change in time. '
        'Acceleration is the change in velocity divided by the change in '
        'time. Single frames are noisy, so the backend fits a smooth curve '
        'through the last few positions and reads the velocity and '
        'acceleration from that curve. This is why the arrows settle a '
        'fraction of a second after the motion changes.',
  ),
  HowItWorks(
    'Forces',
    'Forces are not measured directly. The net force comes from Newton\'s '
        'second law, F = ma, using the mass you entered and the measured '
        'acceleration. Gravity is mg. Other forces, like friction or '
        'tension, are the amount needed to make all the forces add up to '
        'the net force. Normal forces are not drawn, because a flat camera '
        'picture cannot show which way a surface pushes.',
  ),
];

/// How to read the panel under the camera, the same in every experiment.
const readingNotes = [
  HowItWorks(
    'The graph',
    'The graph plots position, velocity or acceleration against time for '
        'the last 10 seconds. Choose which one with the buttons above it. '
        'The solid line is the horizontal part and the dashed line is the '
        'vertical part, measured with up as positive. The slope of the '
        'position graph is the velocity, and the slope of the velocity '
        'graph is the acceleration.',
  ),
  HowItWorks(
    'The energy bar',
    'Kinetic energy is ½mv², from the measured speed. Potential energy is '
        'mgh, from the height above the lowest point. Where friction acts, '
        'thermal energy is the mechanical energy that has gone missing since '
        'the start of the run. If the bar\'s total stays the same size, '
        'energy is conserved.',
  ),
  HowItWorks(
    'Measured against predicted',
    'The card under the readouts puts one number from your run next to '
        'what the textbook model predicts, and says how far apart they are '
        'in percent. Within about 10 percent is a good result for a phone '
        'or laptop camera. A bigger gap usually means the scale was set at '
        'the wrong distance, the camera moved, or the model leaves something '
        'out, like air resistance.',
  ),
];
