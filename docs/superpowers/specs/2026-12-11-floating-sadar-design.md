# Floating Sadar

Owner asked for a small always-visible Sadar surface with current activity, next action, tasks, remaining time and notes, collapsible to a tiny icon. Existing authorization is to implement through a usable build.

Use existing local repositories and timer. Desktop turns the current window into a movable, frameless always-on-top panel; restore returns the original bounds. Browser and iOS show a movable in-app panel. Android uses a native foreground overlay service only after explicit overlay permission and a foreground user action. The native service renders today's schedule locally and calculates countdowns from deadlines while Flutter is backgrounded. It offers expand/collapse, open app and stop. No data is uploaded.

Empty fields stay absent; no personal example goals or task text. Current running timer wins over the scheduled activity. Upcoming activity is explicitly labelled next. Tasks and notes appear below. Panel content scrolls and controls have 44+ logical pixel hit areas. Desktop compact visual icon is 48 pixels with an accessible 48 pixel hit area. Android compact bubble has the same dimensions.

Web cannot place content over unrelated applications. iOS cannot offer arbitrary cross-app overlays. Their in-app behavior must be described accurately. Desktop compositor may restrict always-on-top positioning. Full desktop restore, Android permission denial, service stop, screen-bound dragging, real countdown and empty-data behavior are acceptance conditions.
