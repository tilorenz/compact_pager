/*
 * Copyright 2013  David Edmundson <davidedmundson@kde.org>
 * Copyright 2016  Eike Hein <hein@kde.org>
 * Copyright 2021-2024  Tino Lorenz <tilrnz@gmx.net>
 * Copyright 2022  Diego Miguel <hello@diegomiguel.me>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

import QtQuick
import QtQuick.Controls as QtControls
import QtQuick.Layouts as QtLayouts
import QtQuick.Dialogs as QtDialogs
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support

KCM.SimpleKCM {
	id: layoutGeneralRoot

	property alias cfg_forceLayout: pagerLayout.currentIndex
	property alias cfg_enableDnD: enableDnD.checked
	property alias cfg_enableScrolling: enableScrolling.checked
	property alias cfg_invertScrollDirection: invertScrollDirection.checked
	property alias cfg_wrapPage: wrapPage.checked
	property alias cfg_currentDesktopSelected: currentDesktopSelectedBox.currentIndex
	property alias cfg_actionOnCompactLayout: actionOnCompactLayout.checked
	property alias cfg_stayVisible: stayVisible.checked
	property alias cfg_showDesktopNames: showDesktopNames.checked
	property alias cfg_showWindowIcons: showWindowIcons.checked
	property alias cfg_showOnlyCurrentScreen: showOnlyCurrentScreen.checked
	property alias cfg_hideDesktopsWithoutWindows: hideDesktopsWithoutWindows.checked

	function shellQuote(str) {
		return "'" + str.replace(/'/g, "'\\''") + "'"
	}

	function urlToPath(url) {
		return decodeURIComponent(url.toString().replace(/^file:\/\//, ""))
	}

	function showMessage(type, text) {
		transferMessage.type = type
		transferMessage.text = text
		transferMessage.visible = true
	}

	// the configuration also exposes read-only "<key>Default" entries, skip those
	function settingKeys() {
		const keys = Plasmoid.configuration.keys()
		return keys.filter(key => !(key.endsWith("Default") && keys.includes(key.slice(0, -"Default".length))))
	}

	function exportConfig(path) {
		const config = Plasmoid.configuration
		const settings = {}
		settingKeys().forEach(key => {
			// prefer the values shown on this page so unapplied changes are exported too
			const value = ("cfg_" + key) in layoutGeneralRoot ? layoutGeneralRoot["cfg_" + key] : config[key]
			// colors are value types, store them as "#rrggbb" / "#aarrggbb" strings
			settings[key] = typeof value === "object" ? value.toString() : value
		})
		const json = JSON.stringify({ plugin: Plasmoid.pluginName, config: settings }, null, "\t")
		fileIO.run("printf '%s\\n' " + shellQuote(json) + " > " + shellQuote(path), i18n("Could not write %1", path), stdout => {
			showMessage(Kirigami.MessageType.Positive, i18n("Configuration exported to %1", path))
		})
	}

	function importConfig(path) {
		fileIO.run("cat -- " + shellQuote(path), i18n("Could not read %1", path), stdout => {
			let settings
			try {
				settings = JSON.parse(stdout).config
			} catch (e) {}
			if (!settings || typeof settings !== "object") {
				showMessage(Kirigami.MessageType.Error, i18n("%1 is not a valid Compact Pager configuration file.", path))
				return
			}
			const config = Plasmoid.configuration
			settingKeys().forEach(key => {
				if (!(key in settings)) {
					return
				}
				config[key] = settings[key]
				// keep this page in sync, otherwise applying it would revert the imported values
				if (("cfg_" + key) in layoutGeneralRoot) {
					layoutGeneralRoot["cfg_" + key] = settings[key]
				}
			})
			config.writeConfig()
			showMessage(Kirigami.MessageType.Positive, i18n("Configuration imported from %1", path))
		})
	}

	Plasma5Support.DataSource {
		id: fileIO
		engine: "executable"
		connectedSources: []

		property var pending: ({})

		function run(cmd, errorText, callback) {
			pending[cmd] = { errorText, callback }
			connectSource(cmd)
		}

		onNewData: (sourceName, data) => {
			const job = pending[sourceName]
			delete pending[sourceName]
			disconnectSource(sourceName)
			if (data["exit code"] !== 0) {
				showMessage(Kirigami.MessageType.Error, job.errorText)
			} else {
				job.callback(data.stdout)
			}
		}
	}

	QtDialogs.FileDialog {
		id: exportDialog
		title: i18n("Export Configuration")
		fileMode: QtDialogs.FileDialog.SaveFile
		defaultSuffix: "json"
		nameFilters: [i18n("JSON files (*.json)"), i18n("All files (*)")]
		onAccepted: exportConfig(urlToPath(selectedFile))
	}

	QtDialogs.FileDialog {
		id: importDialog
		title: i18n("Import Configuration")
		fileMode: QtDialogs.FileDialog.OpenFile
		nameFilters: [i18n("JSON files (*.json)"), i18n("All files (*)")]
		onAccepted: importConfig(urlToPath(selectedFile))
	}

	header: Kirigami.InlineMessage {
		id: transferMessage
		visible: false
		showCloseButton: true
	}

	Kirigami.FormLayout {
		id: layoutGeneral

		QtControls.CheckBox {
			id: stayVisible
			text: i18n("Stay visible when there is only one virtual desktop")
		}

		QtControls.CheckBox {
			id: enableDnD
			text: i18n("Enable dropping apps to move")
			QtControls.ToolTip.visible: hovered
			QtControls.ToolTip.text: i18n("Enable drag-and-dropping apps from the task manager to move them to other desktops")
		}

		QtControls.CheckBox {
			id: enableScrolling
			text: i18n("Enable scrolling to change the active desktop")
		}

		QtControls.CheckBox {
			id: invertScrollDirection
			enabled: enableScrolling.checked
			text: i18n("Invert scroll direction")
		}

		QtControls.CheckBox {
			id: wrapPage
			enabled: enableScrolling.checked
			text: i18n("Navigation wraps around")
		}

		QtControls.CheckBox {
			id: showOnlyCurrentScreen
			text: i18n("Only show windows from current Screen in pager")
		}

		QtControls.CheckBox {
			id: hideDesktopsWithoutWindows
			text: i18n("Hide desktops without any windows")
		}

		Item {
			Kirigami.FormData.isSection: true
		}

		QtControls.ButtonGroup {
			buttons: [showDesktopNumbers, showDesktopNames, showWindowIcons]
		}

		QtControls.RadioButton {
			id: showDesktopNumbers
			Kirigami.FormData.label: i18n("What to show in box:")
			text: i18n("Show desktop numbers")
			checked: !showDesktopNames.checked && !showWindowIcons.checked
		}

		QtControls.RadioButton {
			id: showDesktopNames
			text: i18n("Show desktop names")
		}

		QtControls.RadioButton {
			id: showWindowIcons
			text: i18n("Show window icons")
		}

		Item {
			Kirigami.FormData.isSection: true
		}

		QtLayouts.RowLayout {
			QtLayouts.Layout.fillWidth: true

			Kirigami.FormData.label: i18n("Layout:")
			QtControls.ComboBox {
				id: pagerLayout
				model: [i18n("Adaptive"), i18n("Full"), i18n("Compact")]
			}

			QtControls.Button {
				id: infoButton
				icon.name: "dialog-information"
				QtControls.ToolTip.visible: hovered
				QtControls.ToolTip.text: i18n(
					"<b>Adaptive</b>:<br>Switch the layout depending on available space.<br><br><b>Full</b>:<br>Always show full layout.<br><br><b>Compact</b>:<br>Always show compact layout."
				)
			}
		}

		Item {
			Kirigami.FormData.isSection: true
		}

		QtControls.ComboBox {
			id: currentDesktopSelectedBox
			Kirigami.FormData.label: i18n("Selecting current virtual desktop:")

			model: [i18n("Does nothing"), i18n("Shows the desktop"), i18n("Shows overview")]
		}

		QtControls.CheckBox {
			id: actionOnCompactLayout
			text: i18n("Directly do selected action in compact layout\ninstead of expanding full layout")
		}

		Item {
			Kirigami.FormData.isSection: true
		}

		QtLayouts.RowLayout {
			Kirigami.FormData.label: i18n("Configuration:")

			QtControls.Button {
				icon.name: "document-export"
				text: i18n("Export…")
				onClicked: exportDialog.open()
				QtControls.ToolTip.visible: hovered
				QtControls.ToolTip.text: i18n("Save all settings of this pager to a file")
			}

			QtControls.Button {
				icon.name: "document-import"
				text: i18n("Import…")
				onClicked: importDialog.open()
				QtControls.ToolTip.visible: hovered
				QtControls.ToolTip.text: i18n("Load settings from a file and apply them immediately")
			}
		}
	}
}
