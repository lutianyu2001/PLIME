/*
 * SPDX-License-Identifier: LGPL-2.1-or-later
 * SPDX-FileCopyrightText: Copyright 2026 PLIME Contributors
 */
package org.fcitx.fcitx5.android.core.data

import timber.log.Timber
import java.io.File

/**
 * Sets fcitx up for PLIME before it starts. PLIME's Rime data (rime-ice with PinyinLM, and the model) is Rime's
 * shared data, which the APK carries under usr/share/rime-data and [DataManager] puts in place; the Rime user
 * directory keeps only the user's own files and what Rime and the plugin write there.
 *
 * On the first start Rime becomes the default input method. An install of PLIME that put its data into the user
 * directory listed it in `.plime-files` there: those files would take the place of the shared ones (rime-ice's
 * schema, and rime_ice.custom.yaml, whose patch would apply twice), so they are removed, with the list and its stamp.
 *
 * Emoji candidates start off, and Rime keeps a user's choice in user.yaml (var/option/emoji). A choice saved before
 * PLIME started them off, when rime-ice turned them on at every session, is not one the user can be taken to have
 * made, so it is cleared once; `.plime-emoji-off` records that, and a choice made since stays.
 */
object PlimeData {

    private const val STAMP = ".plime-stamp"
    private const val FILES = ".plime-files"
    private const val EMOJI_OFF = ".plime-emoji-off"

    private const val PROFILE = """[Groups/0]
Name=Default
Default Layout=us
DefaultIM=rime

[Groups/0/Items/0]
Name=rime
Layout=

[Groups/0/Items/1]
Name=keyboard-us
Layout=

[GroupOrder]
0=Default
"""

    /**
     * @param userDir fcitx's user directory, the app's external files directory: Rime's user directory is
     *     data/rime under it, fcitx's profile config/profile
     */
    fun setUp(userDir: File) {
        // Rime first, the keyboard second; only while fcitx has no profile, so that a later change by the user stays
        val profile = File(userDir, "config/profile")
        if (!profile.exists()) {
            profile.parentFile?.mkdirs()
            profile.writeText(PROFILE)
        }
        val rimeDir = File(userDir, "data/rime")
        clearSavedEmoji(rimeDir)
        val listFile = File(rimeDir, FILES)
        if (!listFile.exists()) return
        val files = listFile.readLines().map { it.trim() }.filter { it.isNotEmpty() }
        for (f in files) File(rimeDir, f).delete()
        // the directories those files were in, when nothing else is left in them
        files.mapNotNull { File(it).parent }.distinct().sortedByDescending { it.length }
            .forEach { File(rimeDir, it).delete() }
        File(rimeDir, STAMP).delete()
        listFile.delete()
        Timber.i("Removed ${files.size} files of an older PLIME install from $rimeDir")
    }

    /** Removes `emoji:` from var/option in user.yaml, once; the rest of the file stays as it is. */
    private fun clearSavedEmoji(rimeDir: File) {
        val marker = File(rimeDir, EMOJI_OFF)
        if (marker.exists()) return
        val userYaml = File(rimeDir, "user.yaml")
        if (userYaml.exists()) {
            val lines = userYaml.readLines()
            var section = ""
            val kept = lines.filter { line ->
                val indent = line.length - line.trimStart().length
                val key = line.trim().substringBefore(':')
                when {
                    line.isBlank() -> true
                    indent == 0 -> { section = key; true }
                    indent == 2 -> { section = section.substringBefore('/') + "/" + key; true }
                    else -> !(section == "var/option" && indent == 4 && key == "emoji")
                }
            }
            if (kept.size != lines.size) {
                userYaml.writeText(kept.joinToString("\n", postfix = "\n"))
                Timber.i("Cleared the saved emoji option in $userYaml")
            }
        }
        rimeDir.mkdirs()
        marker.writeText("")
    }
}
