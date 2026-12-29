/*****************************************************************************
 * playlists.cpp : Playlists
 ****************************************************************************
 * Copyright (C) 2021 the VideoLAN team
 *
 * Authors: Benjamin Arnaud <bunjee@omega.gg>
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston MA 02110-1301, USA.
 *****************************************************************************/

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include "playlists.hpp"

// VLC includes
#include <vlc_media_library.h>
#include <maininterface/mainctx.hpp>
#include <medialibrary/mlplaylistlistmodel.hpp>
#include <medialibrary/mlcustomcover.hpp>
#include <medialibrary/mlhelper.hpp>
#include <medialibrary/mlqmltypes.hpp>
#include <style/designtokens.hpp>
#include <style/nativestyle.hpp>
#include <util/colorizedsvgicon.hpp>

// Qt includes
#include <QHash>
#include <QListView>
#include <QPainter>
#include <QPainterPath>
#include <QPointer>
#include <QQuickImageProvider>
#include <QStyledItemDelegate>
#include <QVBoxLayout>
#include <QLabel>
#include <QLineEdit>
#include <QDialogButtonBox>
#include <QPushButton>

namespace {

constexpr int ROW_HEIGHT = 48;
constexpr int COVER_SIZE = 32;
constexpr int ROW_PADDING = 8;

/// A playlist: its cover, its name, and what it contains
class PlaylistDelegate : public QStyledItemDelegate
{
public:
    PlaylistDelegate(MLCustomCover * covers, QAbstractItemView * view)
        : QStyledItemDelegate(view)
        , m_covers(covers)
        , m_view(view)
        , m_icon(ColorizedSvgIcon::colorizedIconForWidget(":/menu/playlist.svg", view)) {}

    QSize sizeHint(const QStyleOptionViewItem &, const QModelIndex &) const override
    {
        return QSize(0, ROW_HEIGHT);
    }

    void paint(QPainter * painter, const QStyleOptionViewItem & option, const QModelIndex & index) const override
    {
        const DesignTokens::Tokens tokens = NativeStyle::tokens();

        painter->save();
        painter->setRenderHint(QPainter::Antialiasing);
        painter->setPen(Qt::NoPen);

        const bool selected = option.state & QStyle::State_Selected;

        if (selected || (option.state & QStyle::State_MouseOver))
        {
            painter->setBrush(selected ? tokens.bgSelected : tokens.bgHover);
            painter->drawRoundedRect(option.rect, 8, 8);
        }

        if ((option.state & QStyle::State_HasFocus) && (option.state & QStyle::State_KeyboardFocusChange))
        {
            painter->setBrush(Qt::NoBrush);
            painter->setPen(QPen(tokens.borderFocus, 2));
            painter->drawRoundedRect(QRectF(option.rect).adjusted(1, 1, -1, -1), 7, 7);
            painter->setPen(Qt::NoPen);
        }

        const QRect content = option.rect.adjusted(ROW_PADDING, 0, -ROW_PADDING, 0);

        const auto mirrored = [&option, &content](const QRect & rect) {
            return QStyle::visualRect(option.direction, content, rect);
        };

        const QRect coverRect = mirrored(QRect(content.x(), content.center().y() - COVER_SIZE / 2 + 1,
                                               COVER_SIZE, COVER_SIZE));

        QPainterPath clip;
        clip.addRoundedRect(coverRect, 4, 4);

        const QPixmap pixmap = cover(index);
        if (pixmap.isNull())
        {
            painter->fillPath(clip, selected ? tokens.quietHover : tokens.quiet);
            m_icon.paint(painter, coverRect.adjusted(7, 7, -7, -7));
        }
        else
        {
            painter->save();
            painter->setRenderHint(QPainter::SmoothPixmapTransform);
            painter->setClipPath(clip);
            // the covers are larger than they are high, keep the center
            const int side = std::min(pixmap.width(), pixmap.height());
            painter->drawPixmap(coverRect, pixmap, QRect((pixmap.width() - side) / 2,
                                                         (pixmap.height() - side) / 2, side, side));
            painter->restore();
        }

        const QString details = contents(index);
        const int textX = content.x() + COVER_SIZE + 12;
        const int textWidth = content.right() - textX + 1;

        QFont nameFont = option.font;
        nameFont.setWeight(QFont::Medium);
        QFont detailsFont = option.font;
        if (detailsFont.pixelSize() > 0)
            detailsFont.setPixelSize(detailsFont.pixelSize() * 6 / 7);
        else
            detailsFont.setPointSizeF(detailsFont.pointSizeF() * 6. / 7.);

        const QFontMetrics nameMetrics(nameFont);
        const QFontMetrics detailsMetrics(detailsFont);

        const int textHeight = nameMetrics.height() + (details.isEmpty() ? 0 : detailsMetrics.height());
        const int textY = content.y() + (content.height() - textHeight) / 2;
        const auto alignment = QStyle::visualAlignment(option.direction, Qt::AlignLeft | Qt::AlignVCenter);

        painter->setFont(nameFont);
        painter->setPen(tokens.text);
        painter->drawText(mirrored(QRect(textX, textY, textWidth, nameMetrics.height())), alignment,
                          nameMetrics.elidedText(index.data(Qt::DisplayRole).toString(), Qt::ElideRight, textWidth));

        if (!details.isEmpty())
        {
            painter->setFont(detailsFont);
            painter->setPen(tokens.textSecondary);
            painter->drawText(mirrored(QRect(textX, textY + nameMetrics.height(), textWidth, detailsMetrics.height())),
                              alignment, detailsMetrics.elidedText(details, Qt::ElideRight, textWidth));
        }

        painter->restore();
    }

private:
    static QString contents(const QModelIndex & index)
    {
        QStringList labels;

        const auto add = [&index, &labels](int role, const char * singular, const char * plural) {
            const unsigned count = index.data(role).toUInt();
            if (count > 0)
                labels.append(qfu(vlc_ngettext(singular, plural, count)).arg(count));
        };

        add(MLPlaylistListModel::PLAYLIST_NB_VIDEO, N_("%1 Video"), N_("%1 Videos"));
        add(MLPlaylistListModel::PLAYLIST_NB_AUDIO, N_("%1 Track"), N_("%1 Tracks"));
        add(MLPlaylistListModel::PLAYLIST_NB_UNKNOWN, N_("%1 Other"), N_("%1 Other"));

        return labels.join(QStringLiteral(", "));
    }

    /// returns a null pixmap until the cover is loaded
    QPixmap cover(const QModelIndex & index) const
    {
        const QString url = index.data(MLPlaylistListModel::PLAYLIST_THUMBNAIL).toString();

        const auto it = m_pixmaps.constFind(url);
        if (it != m_pixmaps.cend())
            return *it;

        m_pixmaps.insert(url, {});

        const QString prefix = QStringLiteral("image://%1/").arg(QLatin1String(MLCustomCover::providerId));
        if (!url.startsWith(prefix))
            return {};

        QQuickImageResponse * response = m_covers->requestImageResponse(url.mid(prefix.size()), {});

        connect(response, &QQuickImageResponse::finished, this, [this, url, response]() {
            const std::unique_ptr<QQuickTextureFactory> factory(response->textureFactory());
            if (factory)
            {
                m_pixmaps.insert(url, QPixmap::fromImage(factory->image()));
                m_view->viewport()->update();
            }
        });
        connect(response, &QQuickImageResponse::finished, response, &QObject::deleteLater);

        return {};
    }

    MLCustomCover * m_covers;
    QAbstractItemView * m_view;
    QIcon m_icon;

    mutable QHash<QString, QPixmap> m_pixmaps;
};

}

//-------------------------------------------------------------------------------------------------
// Ctor / dtor
//-------------------------------------------------------------------------------------------------

PlaylistsDialog::PlaylistsDialog(qt_intf_t * _p_intf, const QVariantList &media, MLPlaylistListModel::PlaylistType type, QWindow *parent)
    : QVLCDialog(parent, _p_intf)
{
    MainCtx * mainCtx = p_intf->p_mi;

    assert(mainCtx->hasMediaLibrary());

    setWindowRole("vlc-playlists");

    setWindowTitle(qtr("Add to Playlist"));

    setWindowOpacity(var_InheritFloat(p_intf, "qt-opacity"));

    assert(!media.isEmpty());
    m_ids = media;

    QLabel * count = new QLabel(qtr("%1 Media").arg(m_ids.count()), this);
    count->setProperty("secondary", true);

    //---------------------------------------------------------------------------------------------
    // Existing Playlists

    m_playlists = new QListView(this);
    m_playlists->setMouseTracking(true);
    m_playlists->setVerticalScrollMode(QAbstractItemView::ScrollPerPixel);
    m_playlists->setUniformItemSizes(true);

    QLabel * labelExisting = new QLabel(qtr("Existing Playlist"), this);
    labelExisting->setBuddy(m_playlists);

    m_model = new MLPlaylistListModel(m_playlists);
    m_model->setPlaylistType(type);

    m_model->setMl(mainCtx->getMediaLibrary());

    m_covers = std::make_unique<MLCustomCover>(mainCtx->getMediaLibrary());

    m_playlists->setModel(m_model);
    m_playlists->setItemDelegate(new PlaylistDelegate(m_covers.get(), m_playlists));

    connect(m_playlists, &QListView::clicked,       this, &PlaylistsDialog::onClicked);
    connect(m_playlists, &QListView::doubleClicked, this, &PlaylistsDialog::onDoubleClicked);

    connect(m_playlists->selectionModel(), &QItemSelectionModel::selectionChanged,
            this, &PlaylistsDialog::onSelectionChanged);

    //---------------------------------------------------------------------------------------------
    // New Playlist

    m_lineEdit = new QLineEdit(this);

    QLabel * labelNew = new QLabel(qtr("New Playlist"), this);
    labelNew->setBuddy(m_lineEdit);

    m_error = new QLabel(this);
    m_error->setProperty("error", true);
    m_error->hide();

    connect(m_lineEdit, &QLineEdit::textEdited, this, &PlaylistsDialog::onTextEdited);

    //---------------------------------------------------------------------------------------------
    // Buttons

    QDialogButtonBox * buttonBox = new QDialogButtonBox(QDialogButtonBox::Ok |
                                                        QDialogButtonBox::Cancel,
                                                        Qt::Horizontal, this);

    m_button = buttonBox->button(QDialogButtonBox::Ok);

    m_button->setEnabled(false);

    connect(buttonBox, &QDialogButtonBox::accepted, this, &PlaylistsDialog::accept);
    connect(buttonBox, &QDialogButtonBox::rejected, this, &PlaylistsDialog::reject);

    //---------------------------------------------------------------------------------------------

    QVBoxLayout * layout = new QVBoxLayout(this);

    layout->setContentsMargins(24, 20, 24, 20);
    layout->setSpacing(8);

    layout->addWidget(count);
    layout->addSpacing(8);
    layout->addWidget(labelExisting);
    layout->addWidget(m_playlists, 1);
    layout->addSpacing(8);
    layout->addWidget(labelNew);
    layout->addWidget(m_lineEdit);
    layout->addWidget(m_error);
    layout->addSpacing(12);
    layout->addWidget(buttonBox);

    QVLCTools::restoreWidgetPosition(p_intf, "Playlists", this, QSize(428, 520));

    // without any playlist, there is only a name to type
    const auto showPlaylists = [this, labelExisting]() {
        if (m_model->loading())
            return;

        const bool empty = (m_model->rowCount() == 0);
        labelExisting->setVisible(!empty);
        m_playlists->setVisible(!empty);

        if (empty)
        {
            m_lineEdit->setFocus();
            this->layout()->activate();
            resize(width(), minimumSizeHint().height());
        }
        else if (!m_playlists->selectionModel()->hasSelection() && m_lineEdit->text().isEmpty())
            m_playlists->setCurrentIndex(m_model->index(0, 0));
    };
    connect(m_model, &MLBaseModel::loadingChanged, this, showPlaylists);
    showPlaylists();
}

PlaylistsDialog::~PlaylistsDialog()
{
    // the window is lower without the list
    if (!m_playlists->isHidden())
        QVLCTools::saveWidgetPosition(p_intf, "Playlists", this);
}

//-------------------------------------------------------------------------------------------------
// Private slots
//-------------------------------------------------------------------------------------------------

void PlaylistsDialog::onClicked()
{
    // NOTE: We clear the lineEdit when the list is selected.
    m_lineEdit->clear();
    setError({});

    m_button->setEnabled(true);
}

void PlaylistsDialog::onDoubleClicked()
{
    if (m_button->isEnabled() == false)
        return;

    accept();
}

//-------------------------------------------------------------------------------------------------

void PlaylistsDialog::onSelectionChanged()
{
    if (!m_playlists->selectionModel()->hasSelection())
        return;

    // NOTE: The list can also be selected with the keyboard.
    onClicked();
}

void PlaylistsDialog::onTextEdited()
{
    // NOTE: We clear the list selection when we edit the 'new playlist' field.
    m_playlists->clearSelection();

    setError({});

    m_button->setEnabled(!m_lineEdit->text().trimmed().isEmpty());

    checkName();
}

void PlaylistsDialog::checkName()
{
    const QString name = m_lineEdit->text().trimmed();
    if (name.isEmpty())
        return;

    struct Ctx { bool used = false; };

    p_intf->p_mi->getMediaLibrary()->runOnMLThread<Ctx>(this,
    //ML thread
    [name](vlc_medialibrary_t * ml, Ctx & ctx)
    {
        const vlc_ml_query_params_t query = vlc_ml_query_params_create();
        const ml_unique_ptr<vlc_ml_playlist_list_t> list(vlc_ml_list_playlists(ml, &query, VLC_ML_PLAYLIST_TYPE_ALL));
        if (!list)
            return;

        for (const vlc_ml_playlist_t & playlist : ml_range_iterate<vlc_ml_playlist_t>(list))
            if (name.compare(qfu(playlist.psz_name), Qt::CaseInsensitive) == 0)
                ctx.used = true;
    },
    //UI thread
    [this, name](quint64, const Ctx & ctx)
    {
        // the text was changed in the meantime
        if (!ctx.used || m_lineEdit->text().trimmed() != name)
            return;

        setError(qtr("This name is already used"));
        m_button->setEnabled(false);
    });
}

void PlaylistsDialog::setError(const QString & error)
{
    m_error->setText(error);
    m_error->setVisible(!error.isEmpty());
    m_lineEdit->setAccessibleDescription(error);
}

void PlaylistsDialog::accept()
{
    // NOTE: Return in the text field does not go through the button.
    if (!m_button->isEnabled())
        return;

    const QString text = m_lineEdit->text();

    if (text.isEmpty())
    {
        const QModelIndex index = m_playlists->currentIndex();
        if (!index.isValid() || !m_playlists->selectionModel()->isSelected(index))
            return;

        const MLItemId playlistId = m_model->getItemId(index.row());
        m_model->append(playlistId, m_ids);
    }
    else
    {
        if (text.trimmed().isEmpty())
            return;

        m_model->create(text, m_ids);
    }

    // Model is asynchronous, we need to wait for the model to complete processing...
    if (Q_LIKELY(m_model->transactionPending())) // Same thread, TOCTOU is not relevant.
    {
        hide();

        connect(m_model, &MLPlaylistListModel::transactionPendingChanged, this, [this](bool done) {
            if (!done)
                QVLCDialog::accept();
            }, Qt::SingleShotConnection);
    }
    else
    {
        QVLCDialog::accept();
    }
}
