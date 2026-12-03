"""Turning Flatpak on installs Flatpak when missing and sets up Flathub."""

from __future__ import annotations

import os
import unittest
from unittest import mock

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

from appgrid import controller as controller_mod
from appgrid.qt import QGuiApplication
from appgrid.services import jobs, progress
from appgrid.services import worker as worker_mod
from appgrid.services.jobs import CancelledError
from appgrid.services.worker import ActionWorker


_APP = QGuiApplication.instance() or QGuiApplication([])


class EnableFlatpakWorkerTests(unittest.TestCase):
    def setUp(self) -> None:
        jobs.reset()
        progress.set_reporter(None)
        patcher = mock.patch.object(ActionWorker, "flatpak_installable", return_value=True)
        patcher.start()
        self.addCleanup(patcher.stop)

    def _patches(self, *, which, remotes=("flathub",)):
        return (
            mock.patch.object(worker_mod.shutil, "which", side_effect=which),
            mock.patch.object(worker_mod, "install_packages"),
            mock.patch.object(worker_mod, "ensure_flathub_remote", return_value="flathub"),
            mock.patch.object(
                worker_mod, "scope_has_remote", side_effect=lambda scope, name: name in remotes
            ),
            mock.patch.object(worker_mod, "refresh_appstream"),
        )

    def test_installs_flatpak_then_adds_flathub(self) -> None:
        present = {"flatpak": False}

        def which(name: str):
            return "/usr/bin/flatpak" if present["flatpak"] else None

        p_which, p_install, p_remote, p_has, p_refresh = self._patches(which=which)
        with p_which, p_install as install, p_remote as remote, p_has, p_refresh as refresh:
            install.side_effect = lambda names: present.update(flatpak=True)
            message = ActionWorker.enable_flatpak()
        install.assert_called_once_with(["flatpak"])
        remote.assert_called_once_with()
        refresh.assert_called_once_with(force=True)
        self.assertIn("Log out", message)

    def test_skips_install_when_flatpak_present(self) -> None:
        p_which, p_install, p_remote, p_has, p_refresh = self._patches(
            which=lambda name: "/usr/bin/flatpak"
        )
        with p_which, p_install as install, p_remote as remote, p_has, p_refresh as refresh:
            message = ActionWorker.enable_flatpak()
        install.assert_not_called()
        remote.assert_called_once_with()
        refresh.assert_called_once_with(force=True)
        self.assertNotIn("Log out", message)

    def test_fails_when_install_does_not_provide_flatpak(self) -> None:
        p_which, p_install, p_remote, p_has, p_refresh = self._patches(which=lambda name: None)
        with p_which, p_install, p_remote as remote, p_has, p_refresh:
            with self.assertRaisesRegex(RuntimeError, "could not be installed"):
                ActionWorker.enable_flatpak()
        remote.assert_not_called()

    def test_fails_when_flathub_cannot_be_added(self) -> None:
        p_which, p_install, p_remote, p_has, p_refresh = self._patches(
            which=lambda name: "/usr/bin/flatpak", remotes=()
        )
        with p_which, p_install, p_remote, p_has, p_refresh as refresh:
            with self.assertRaisesRegex(RuntimeError, "Could not add"):
                ActionWorker.enable_flatpak()
        refresh.assert_not_called()

    def test_install_cancel_propagates(self) -> None:
        p_which, p_install, p_remote, p_has, p_refresh = self._patches(which=lambda name: None)
        with p_which, p_install as install, p_remote as remote, p_has, p_refresh:
            install.side_effect = CancelledError("Cancelled.")
            with self.assertRaises(CancelledError):
                ActionWorker.enable_flatpak()
        remote.assert_not_called()


class FlatpakPackageListTests(unittest.TestCase):
    def setUp(self) -> None:
        jobs.reset()
        progress.set_reporter(None)

    def test_installable_reads_candidate(self) -> None:
        with mock.patch.object(worker_mod.shutil, "which", return_value="/usr/bin/apt-cache"), \
             mock.patch.object(worker_mod, "run_capture") as run:
            run.return_value.stdout = "flatpak:\n  Installed: (none)\n  Candidate: 1.14.6-1\n"
            self.assertTrue(ActionWorker.flatpak_installable())
            run.return_value.stdout = "flatpak:\n  Installed: (none)\n  Candidate: (none)\n"
            self.assertFalse(ActionWorker.flatpak_installable())
            run.return_value.stdout = "N: Unable to locate package flatpak\n"
            self.assertFalse(ActionWorker.flatpak_installable())

    def test_refreshes_lists_before_install_when_flatpak_unknown(self) -> None:
        known = {"yes": False}
        present = {"flatpak": False}
        with mock.patch.object(ActionWorker, "flatpak_installable", side_effect=lambda: known["yes"]), \
             mock.patch.object(worker_mod.shutil, "which",
                               side_effect=lambda n: "/usr/bin/flatpak" if present["flatpak"] else None), \
             mock.patch.object(worker_mod, "refresh_package_indexes",
                               side_effect=lambda prefer_helper=False: known.update(yes=True)) as refresh, \
             mock.patch.object(worker_mod, "install_packages",
                               side_effect=lambda n: present.update(flatpak=True)) as install, \
             mock.patch.object(worker_mod, "ensure_flathub_remote", return_value="flathub"), \
             mock.patch.object(worker_mod, "scope_has_remote", return_value=True), \
             mock.patch.object(worker_mod, "refresh_appstream"):
            ActionWorker.enable_flatpak()
        refresh.assert_called_once_with(prefer_helper=True)
        install.assert_called_once_with(["flatpak"])

    def test_fails_clearly_when_still_unknown_after_refresh(self) -> None:
        with mock.patch.object(ActionWorker, "flatpak_installable", return_value=False), \
             mock.patch.object(worker_mod.shutil, "which", return_value=None), \
             mock.patch.object(worker_mod, "refresh_package_indexes"), \
             mock.patch.object(worker_mod, "install_packages") as install:
            with self.assertRaisesRegex(RuntimeError, "not available"):
                ActionWorker.enable_flatpak()
        install.assert_not_called()


class PackageKitAuthFallbackTests(unittest.TestCase):
    def test_pkgcli_auth_failure_falls_back_to_helper(self) -> None:
        from appgrid.services import packagekit

        message = "Error: Failed to obtain authentication."
        self.assertTrue(packagekit._looks_helper_fallback(message))
        self.assertFalse(packagekit._looks_wrong_password(message))

        calls: list[str] = []
        with mock.patch.object(packagekit, "_packagekit_cli", return_value=("/usr/bin/pkgcli", "pkgcli")), \
             mock.patch.object(packagekit, "_helper", return_value="/usr/bin/appgrid-apt-helper"), \
             mock.patch.object(packagekit, "run_streaming", return_value=(1, message)), \
             mock.patch.object(packagekit, "_run_helper",
                               side_effect=lambda action, pkgs: calls.append(action)):
            packagekit.install_packages(["flatpak"])
        self.assertEqual(calls, ["install"])


class RegistryRefreshPluginsTests(unittest.TestCase):
    def test_flatpak_backend_registered_once_the_tool_appears(self) -> None:
        from appgrid.backends import registry as registry_mod

        with mock.patch.object(registry_mod, "is_debian_family", return_value=True), \
             mock.patch.object(registry_mod.AptBackend, "available", return_value=True), \
             mock.patch.object(registry_mod.FlatpakBackend, "available", return_value=False):
            reg = registry_mod.BackendRegistry()
        self.assertNotIn("flatpak", reg.plugins)
        self.assertEqual(reg.backend_names(True), ["apt"])
        with mock.patch.object(registry_mod, "is_debian_family", return_value=True), \
             mock.patch.object(registry_mod.FlatpakBackend, "available", return_value=True):
            reg.refresh_plugins()
        self.assertIn("flatpak", reg.plugins)
        self.assertEqual(reg.backend_names(True), ["apt", "flatpak"])


class RefreshHelperTests(unittest.TestCase):
    def test_prefer_helper_runs_apt_update_through_helper(self) -> None:
        from appgrid.services import packagekit

        with mock.patch.object(packagekit, "_helper", return_value="/usr/bin/appgrid-apt-helper"), \
             mock.patch.object(packagekit, "_run_helper") as helper, \
             mock.patch.object(packagekit, "_packagekit_then_helper") as pk:
            packagekit.refresh_package_indexes(prefer_helper=True)
        helper.assert_called_once_with("refresh", [])
        pk.assert_not_called()

    def test_default_refresh_still_uses_packagekit_first(self) -> None:
        from appgrid.services import packagekit

        with mock.patch.object(packagekit, "_packagekit_then_helper", return_value=True) as pk, \
             mock.patch.object(packagekit, "_run_helper") as helper:
            packagekit.refresh_package_indexes()
        pk.assert_called_once()
        helper.assert_not_called()


class _FakeSettings:
    def __init__(self, enabled: bool = False) -> None:
        self.flatpak_enabled = enabled


class ControllerFlatpakToggleTests(unittest.TestCase):
    def _controller(self, *, enabled: bool = False, flatpak_installed: bool = False):
        with mock.patch.object(controller_mod, "AppSettings", return_value=_FakeSettings(enabled)), \
             mock.patch.object(controller_mod.shutil, "which",
                               return_value="/usr/bin/flatpak" if flatpak_installed else None), \
             mock.patch.object(controller_mod, "is_debian_family", return_value=True), \
             mock.patch.object(controller_mod.AppController, "reload"), \
             mock.patch.object(controller_mod.AppController, "_reload"):
            ctl = controller_mod.AppController()
        ctl._busy = False
        return ctl

    def test_enable_does_not_flip_setting_until_setup_succeeds(self) -> None:
        ctl = self._controller()
        started: list[str] = []
        ctl._run = lambda action: (started.append(action), setattr(ctl, "_active_action", action))
        ctl.setFlatpakEnabled(True)
        self.assertEqual(started, ["enable-flatpak"])
        self.assertFalse(ctl.flatpakEnabled)

        ctl._reload_after_action = lambda: None
        ctl._on_ok("Flatpak and Flathub are ready.")
        self.assertTrue(ctl.flatpakEnabled)

    def test_failed_setup_leaves_flatpak_off(self) -> None:
        ctl = self._controller()
        ctl._run = lambda action: setattr(ctl, "_active_action", action)
        ctl._reload_after_action = lambda: None
        ctl.setFlatpakEnabled(True)
        ctl._on_fail("Authentication failed")
        self.assertFalse(ctl.flatpakEnabled)

    def test_cancelled_setup_resets_switch(self) -> None:
        ctl = self._controller()
        ctl._run = lambda action: setattr(ctl, "_active_action", action)
        ctl._reload_after_action = lambda: None
        changed: list[bool] = []
        ctl.settingsChanged.connect(lambda: changed.append(True))
        ctl.setFlatpakEnabled(True)
        ctl._active_action = "cancelling"
        ctl._on_fail("Cancelled.")
        self.assertFalse(ctl.flatpakEnabled)
        self.assertTrue(changed)

    def test_busy_controller_refuses_and_resyncs_switch(self) -> None:
        ctl = self._controller()
        ctl._busy = True
        changed: list[bool] = []
        ctl.settingsChanged.connect(lambda: changed.append(True))
        ctl.setFlatpakEnabled(True)
        self.assertFalse(ctl.flatpakEnabled)
        self.assertTrue(changed)

    def test_disable_is_immediate(self) -> None:
        ctl = self._controller(enabled=True, flatpak_installed=True)
        ctl.reload = lambda: None
        ctl.setFlatpakEnabled(False)
        self.assertFalse(ctl.flatpakEnabled)

    def test_first_launch_without_apt_lists_refreshes_once(self) -> None:
        ctl = self._controller()
        with mock.patch.object(controller_mod.glob, "glob", return_value=[]):
            self.assertTrue(ctl._needs_first_index_refresh())
        cdrom = ["/var/lib/apt/lists/_cdrom_dists_resolute_main_binary-amd64_Packages"]
        with mock.patch.object(controller_mod.glob, "glob", return_value=cdrom):
            self.assertTrue(ctl._needs_first_index_refresh())
        net = [*cdrom, "/var/lib/apt/lists/archive.ubuntu.com_ubuntu_dists_resolute_main_binary-amd64_Packages.lz4"]
        with mock.patch.object(controller_mod.glob, "glob", return_value=net):
            self.assertFalse(ctl._needs_first_index_refresh())
        ctl._demo = True
        with mock.patch.object(controller_mod.glob, "glob", return_value=[]):
            self.assertFalse(ctl._needs_first_index_refresh())

    def test_stale_enabled_setting_without_flatpak_is_reset(self) -> None:
        ctl = self._controller(enabled=True, flatpak_installed=False)
        self.assertFalse(ctl.flatpakEnabled)


if __name__ == "__main__":
    unittest.main()
