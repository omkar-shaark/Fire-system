# Project handover

## State

The backend, database, simulator and live updates work and are tested. The Flutter interface is a responsive dashboard with dark and light themes that compiles, passes its tests and has been viewed in Chrome. Deployment files are written but have not been run. Details are in [DEVELOPMENT_PROGRESS.md](DEVELOPMENT_PROGRESS.md).

**It is not ready for client use.**

## Next steps, in order

1. Run `scripts/check-frontend.cmd` and fix what it reports. Commit the `pubspec.lock` it creates.
2. Run the application locally ([README](../README.md)) and go through the simulator scenarios in the browser, on desktop and phone sizes.
3. Deploy to staging. Check that one controller login cannot publish as another, and practice a restore.
4. Get the hardware answers in [DEVICE_DATA_CONTRACT.md](DEVICE_DATA_CONTRACT.md), Part 2, and write the adapter.
5. Test every signal on site against the physical panel, with qualified fire-system personnel.
6. Deploy to production, with uptime monitoring and daily backups.

## Decisions worth knowing

- The project sits at the repository root instead of in a nested `SAARK_FIRE` folder.
- Sign-in is backend-managed, because no Firebase configuration was available.
- Communication loss counts in the total and appears above the groups, not inside one.
- The interface follows the original specification: a responsive dashboard, dark by default with a light theme. It has a collapsible sidebar on desktops, an icon rail on tablets and a bottom bar on phones. It replaced a light, phone-only version on 1 January 2027.
- Normal conditions look quiet. Solid red and amber are reserved for faults and lost contact.
- The dashboard opens with one overall status, which names open faults. It is green only while the controller is reporting and no fault is open.
- A symbol turns only while valid running feedback is arriving.
- Pressure limits are off until a limit and its approver are both recorded.

## Assumptions about hardware, all unverified

- A controller reports at least once per timeout (60 seconds in production), with a correct clock.
- Mode, running and trip arrive together for each item.
- Pressures are in bar and the battery is in volts.
- Every pump has a trip contact and a power-fault signal.
- "Diesel Equipment" is a placeholder. Its label and type are set in the site file.

## Joining the SAARK BMS later

- The BMS can call this API with bearer tokens. No database move is needed.
- Tenant, site, controller, equipment and sensor ids are permanent UUIDs. Keep them if data is migrated.
- To move identity, add an `AuthProvider` for the BMS, then fill `authProvider` and `authProviderUid` for each user. Keep `User.id`, since memberships and the audit log refer to it. Existing passwords cannot be exported, only replaced.
- If both systems keep separate tenants, record which BMS tenant matches each fire tenant before merging.
- The Flutter equipment, group and chart widgets take plain models, so they can move to a shared package.
