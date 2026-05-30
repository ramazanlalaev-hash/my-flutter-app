import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
}

const FB_APP_ID = Deno.env.get('FB_APP_ID')!
const FB_APP_SECRET = Deno.env.get('FB_APP_SECRET')!
const FB_REDIRECT_URI = Deno.env.get('FB_REDIRECT_URI')!
const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!

const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const url = new URL(req.url)
    const code = url.searchParams.get('code')
    const state = url.searchParams.get('state')
    const error = url.searchParams.get('error')

    console.log('OAuth callback', { hasCode: !!code, state, error })

    if (error) {
      return generateRedirectHTML('cancelled', 'You cancelled Instagram connection')
    }

    if (!code) {
      return generateRedirectHTML('error', 'No authorization code from Facebook')
    }

    const tokenUrl = new URL('https://graph.facebook.com/v21.0/oauth/access_token')
    tokenUrl.searchParams.set('client_id', FB_APP_ID)
    tokenUrl.searchParams.set('client_secret', FB_APP_SECRET)
    tokenUrl.searchParams.set('redirect_uri', FB_REDIRECT_URI)
    tokenUrl.searchParams.set('code', code)

    const tokenRes = await fetch(tokenUrl.toString())
    const tokenData = await tokenRes.json()

    if (tokenData.error) {
      console.error('Token error:', tokenData.error)
      return generateRedirectHTML('error', 'Token exchange failed: ' + tokenData.error.message)
    }

    const longTokenUrl = new URL('https://graph.facebook.com/v21.0/oauth/access_token')
    longTokenUrl.searchParams.set('grant_type', 'fb_exchange_token')
    longTokenUrl.searchParams.set('client_id', FB_APP_ID)
    longTokenUrl.searchParams.set('client_secret', FB_APP_SECRET)
    longTokenUrl.searchParams.set('fb_exchange_token', tokenData.access_token)

    const longTokenRes = await fetch(longTokenUrl.toString())
    const longTokenData = await longTokenRes.json()
    
    if (longTokenData.error) {
      return generateRedirectHTML('error', 'Long-lived token error')
    }

    const userToken = longTokenData.access_token

    const pagesRes = await fetch(
      'https://graph.facebook.com/v21.0/me/accounts?access_token=' + userToken
    )
    const pagesData = await pagesRes.json()

    if (!pagesData.data || pagesData.data.length === 0) {
      return generateRedirectHTML('error', 'No Facebook Pages found.')
    }

    const connectedAccounts = []
    for (const page of pagesData.data) {
      const igRes = await fetch(
        'https://graph.facebook.com/v21.0/' + page.id + '?fields=instagram_business_account{id,username,profile_picture_url}&access_token=' + page.access_token
      )
      const igData = await igRes.json()

      if (igData.instagram_business_account) {
        connectedAccounts.push({
          fb_page_id: page.id,
          fb_page_name: page.name,
          page_access_token: page.access_token,
          ig_business_id: igData.instagram_business_account.id,
          ig_username: igData.instagram_business_account.username,
          ig_profile_picture: igData.instagram_business_account.profile_picture_url,
        })
      }
    }

    if (connectedAccounts.length === 0) {
      return generateRedirectHTML('error', 'No Instagram Business accounts found.')
    }

    const deviceId = state || 'unknown'
    let { data: user } = await supabase
      .from('users')
      .select('id')
      .eq('device_id', deviceId)
      .maybeSingle()

    if (!user) {
      const { data: newUser } = await supabase
        .from('users')
        .insert({
          device_id: deviceId,
          display_name: 'User ' + deviceId.substring(0, 8)
        })
        .select()
        .single()
      user = newUser
    }

    for (const acc of connectedAccounts) {
      await supabase
        .from('businesses')
        .upsert({
          user_id: user!.id,
          display_name: acc.ig_username,
          fb_page_id: acc.fb_page_id,
          ig_business_id: acc.ig_business_id,
          instagram_username: acc.ig_username,
          profile_picture_url: acc.ig_profile_picture,
          access_token: acc.page_access_token,
          is_active: true,
          auto_reply_enabled: false,
          oauth_completed_at: new Date().toISOString(),
        }, { 
          onConflict: 'ig_business_id',
        })
    }

    return generateRedirectHTML(
      'success',
      'Connected ' + connectedAccounts.length + ' Instagram account(s)',
      connectedAccounts.map(a => a.ig_username)
    )

  } catch (err) {
    console.error('Error:', err)
    return generateRedirectHTML('error', 'System error: ' + err.message)
  }
})

function generateRedirectHTML(status: string, message: string, accounts: string[] = []) {
  const isSuccess = status === 'success'
  const isCancelled = status === 'cancelled'
  
  const titleText = isSuccess ? 'Done!' : isCancelled ? 'Cancelled' : 'Oops!'
  // HTML entities вместо эмодзи (no encoding issues!)
  const iconEmoji = isSuccess ? '&#127881;' : isCancelled ? '&#128075;' : '&#10060;'
  const buttonText = isSuccess ? 'Back to app' : 'Close'
  const gradient = isSuccess ? '#10B981,#059669' : '#EF4444,#DC2626'
  const buttonColor = isSuccess ? '#10B981' : '#EF4444'
  
  const accountsHTML = accounts.length > 0 
    ? '<div class="accounts"><strong>Connected:</strong><br>' + accounts.map(a => '@' + a).join('<br>') + '</div>'
    : ''
  
  const autoRedirect = isSuccess ? 'setTimeout(returnToApp,3000);' : ''
  
  const html = '<!DOCTYPE html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0"><title>' + titleText + '</title><style>*{margin:0;padding:0;box-sizing:border-box}body{font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif;background:linear-gradient(135deg,' + gradient + ');min-height:100vh;display:flex;align-items:center;justify-content:center;color:white;padding:20px}.card{background:rgba(255,255,255,.1);backdrop-filter:blur(10px);border-radius:24px;padding:48px 32px;text-align:center;max-width:400px;width:100%;box-shadow:0 25px 50px -12px rgba(0,0,0,.25)}.icon{font-size:80px;margin-bottom:24px}h1{font-size:28px;margin-bottom:16px}p{font-size:16px;opacity:.9;margin-bottom:32px;line-height:1.5}.accounts{background:rgba(255,255,255,.15);border-radius:12px;padding:16px;margin-bottom:24px;font-size:14px}.button{background:white;color:' + buttonColor + ';border:none;border-radius:12px;padding:14px 32px;font-size:16px;font-weight:600;cursor:pointer;width:100%}</style></head><body><div class="card"><div class="icon">' + iconEmoji + '</div><h1>' + titleText + '</h1><p>' + message + '</p>' + accountsHTML + '<button class="button" onclick="returnToApp()">' + buttonText + '</button></div><script>function returnToApp(){window.location.href="aibotapp://oauth-callback?status=' + status + '";setTimeout(function(){window.close()},500)}' + autoRedirect + '</script></body></html>'

  return new Response(html, {
    status: 200,
    headers: { 
      ...corsHeaders, 
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
    },
  })
}
