# CarPlay driving task entitlement request

Entitlement: `com.apple.developer.carplay-driving-task`. Submit at <https://developer.apple.com/contact/carplay/>, signed in with the company account. The form needs a login, so its exact fields were not checked. The texts below come in three lengths to fit.

## App

- Name: Tempo
- Bundle ID: `si.sekcijsko.sekcijskoMerjenje`
- Category: Driving task
- Minimum iOS: 17
- Status: in development, not on the App Store yet

## One sentence

Tempo helps drivers keep to the limit in average-speed enforcement sections by showing the section, its limit and their average so far.

## Short description

In average-speed enforcement sections, a driver's average is measured between two points on the motorway. A car's instruments show the current speed, but not the average since the section began, so drivers cannot tell whether they are keeping to the limit that is enforced. Tempo works this out on the iPhone from its location. In CarPlay it would show four items: the name of the section, its speed limit, the average so far and the distance to the end of the section.

## Full description

**The task.** Slovenia enforces average speed on fixed motorway sections. To comply, a driver must know three things while driving: that they are in a section, what its limit is, and what their average is so far. Tempo provides exactly these. The task starts and ends with the section and has no use outside the vehicle.

**Why CarPlay.** The information matters only while driving, when the driver should not look at or handle the iPhone. With CarPlay, the phone can stay out of reach.

**What the driver sees.** One information template with the section name, its speed limit, the average so far and the remaining distance. When the section ends, the final average is shown. Outside a section, the template says that Tempo is waiting for the next one. There is no map, list of locations, advertising, account or settings screen in CarPlay.

**Refresh.** Items are refreshed periodically at most once every 10 seconds. The start and end of a section update the template when they happen. Tempo does not show the current speed or any other real-time value in CarPlay.

**Interaction.** Nothing has to be tapped while driving. Every CarPlay flow works without the iPhone, and no message asks the driver to pick it up.

**Notifications.** On iOS 18.4 and later, Tempo would use CarPlay notifications only for the start of a section and for exceeding its limit. The driver can turn them off.

**Safety.** Tempo is informational. It never suggests speeding up, and it tells drivers to follow posted signs and road conditions.

**Privacy.** Location is processed on the iPhone. There is no account, analytics or server, and Tempo does not store the route.

## Before submitting

- The CarPlay app is not built. Development starts after approval, so there are no CarPlay screenshots to attach.
- If the form asks for an App Store link, say that the app has not been released.
- After approval, the entitlement must be added to an App ID and a provisioning profile. That is a separate decision for the founder.

Rules checked in Apple's CarPlay Developer Guide, October 2026: driving task guidelines, templates, notifications and entitlement keys.
