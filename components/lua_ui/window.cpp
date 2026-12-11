#include "window.hpp"

#include <MyGUI_Delegate.h>
#include <MyGUI_MouseButton.h>
#include <MyGUI_Types.h>

namespace LuaUi
{
    LuaWindow::LuaWindow()
        : mCaption(nullptr)
    {
    }

    void LuaWindow::updateTemplate()
    {
        for (auto& [w, _] : mActionWidgets)
        {
#if MYGUI_VERSION >= MYGUI_DEFINE_VERSION(3, 4, 2)
            w->eventMouseButtonPressed.clear();
            w->eventMouseDrag.clear();
#endif
        }
        mActionWidgets.clear();

        WidgetExtension* captionWidget = findDeepInTemplates("caption");
        mCaption = dynamic_cast<LuaText*>(captionWidget);

        if (mCaption)
            mActionWidgets.emplace(mCaption->widget(), mCaption);
        for (WidgetExtension* ext : findAllInTemplates("action"))
            mActionWidgets.emplace(ext->widget(), ext);

        for (auto& [w, _] : mActionWidgets)
        {
            w->eventMouseButtonPressed += MyGUI::newDelegate(this, &LuaWindow::notifyMousePress);
            w->eventMouseDrag += MyGUI::newDelegate(this, &LuaWindow::notifyMouseDrag);
        }

        WidgetExtension::updateTemplate();
    }

    void LuaWindow::updateProperties()
    {
        if (mCaption)
            mCaption->setCaption(propertyValue("caption", std::string()));
        mMinimumSize = propertyValue("minSize", MyGUI::IntSize());
        mMoveResize = MyGUI::IntCoord();
        clearForced();
        WidgetExtension::updateProperties();
    }

    const std::vector<std::string_view>& LuaWindow::allUsedProperties() const
    {
        static std::vector<std::string_view> usedProps = std::invoke([this] {
            std::vector<std::string_view> props = { "caption", "minSize" };
            auto baseProps = WidgetExtension::allUsedProperties();
            props.insert(props.end(), baseProps.begin(), baseProps.end());
            return props;
        });
        return usedProps;
    }

    void LuaWindow::notifyMousePress(MyGUI::Widget* sender, int left, int top, MyGUI::MouseButton id)
    {
        if (id != MyGUI::MouseButton::Left)
            return;

        mPreviousMouse.left = left;
        mPreviousMouse.top = top;
        // forceCoord takes absolute coordinates. Start each gesture at the
        // current rectangle so moving preserves size and resizing preserves position.
        mMoveResize = widget()->getCoord();

        WidgetExtension* ext = mActionWidgets[sender];

        mChangeScale = MyGUI::IntCoord(
            ext->externalValue("move", MyGUI::IntPoint(1, 1)), ext->externalValue("resize", MyGUI::IntSize(0, 0)));
    }

    void LuaWindow::notifyMouseDrag(MyGUI::Widget* /*sender*/, int left, int top, MyGUI::MouseButton id)
    {
        if (id != MyGUI::MouseButton::Left)
            return;

        MyGUI::IntCoord change = mChangeScale;
        change.left *= (left - mPreviousMouse.left);
        change.top *= (top - mPreviousMouse.top);
        change.width *= (left - mPreviousMouse.left);
        change.height *= (top - mPreviousMouse.top);

        mMoveResize = mMoveResize + change;
        auto rect = mMoveResize;
        if (mChangeScale.width != 0 && mMinimumSize.width > 0 && rect.width < mMinimumSize.width)
        {
            if (mChangeScale.left != 0)
                rect.left += rect.width - mMinimumSize.width;
            rect.width = mMinimumSize.width;
        }
        if (mChangeScale.height != 0 && mMinimumSize.height > 0 && rect.height < mMinimumSize.height)
        {
            if (mChangeScale.top != 0)
                rect.top += rect.height - mMinimumSize.height;
            rect.height = mMinimumSize.height;
        }
        forceCoord(rect);
        updateCoord();

        mPreviousMouse.left = left;
        mPreviousMouse.top = top;

        protectedCall([this](LuaUtil::LuaView& view) {
            sol::table table = view.newTable();
            table["position"] = osg::Vec2f(static_cast<float>(mCoord.left), static_cast<float>(mCoord.top));
            table["size"] = osg::Vec2f(static_cast<float>(mCoord.width), static_cast<float>(mCoord.height));
            triggerEvent("windowDrag", table);
        });
    }
}
