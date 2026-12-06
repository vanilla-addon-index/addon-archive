local G=Goblinomics
local B={path="Interface\\AddOns\\Goblinomics\\Media\\"}
G.Branding=B

function B:Texture(parent,file,x,y,width,height,left,right,top,bottom)
    if type(parent.CreateTexture)~="function" then return nil end
    local texture
    local ok,result=pcall(function()
        texture=parent:CreateTexture(nil,"ARTWORK")
        texture:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); texture:SetWidth(width); texture:SetHeight(height)
        if texture:SetTexture(B.path..file)==false then return nil end
        texture:SetTexCoord(left or 0,right or 1,top or 0,bottom or 1)
        return texture
    end)
    if ok and result then return result end
    if texture and texture.Hide then texture:Hide() end
    return nil
end

function B:Wordmark(parent,x,y,width)
    return self:Texture(parent,"Wordmark",x,y,width,width/3,0,510/512,0,170/256)
end

function B:About(parent,x,y,width)
    local left=self:Texture(parent,"AboutLeft",x,y,width/2,width/2)
    local right=self:Texture(parent,"AboutRight",x+width/2,y,width/2,width/2)
    return left,right
end

function B:Guild(parent,x,y,size)
    return self:Texture(parent,"ThunderClan",x,y,size,size)
end
