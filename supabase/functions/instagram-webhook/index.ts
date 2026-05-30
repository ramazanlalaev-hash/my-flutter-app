// ═══════════════════════════════════════════════════════════════
// Instagram Webhook Handler v4.0 FINAL
// ═══════════════════════════════════════════════════════════════

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { GoogleGenerativeAI } from 'https://esm.sh/@google/generative-ai@0.21.0'

const WEBHOOK_VERIFY_TOKEN = Deno.env.get('WEBHOOK_VERIFY_TOKEN')!
const GEMINI_API_KEY = Deno.env.get('GEMINI_API_KEY')!

const supabase = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
)

const genAI = new GoogleGenerativeAI(GEMINI_API_KEY)

const MODEL_FALLBACK_CHAIN = [
  'gemini-2.5-flash',
  'gemini-2.0-flash',
  'gemini-1.5-flash',
]

async function generateWithFallback(
  systemPrompt: string,
  userMessage: string,
): Promise<string> {
  let lastError: any = null

  for (const modelName of MODEL_FALLBACK_CHAIN) {
    console.log(`🤖 Trying model: ${modelName}`)
    const model = genAI.getGenerativeModel({ model: modelName })

    for (let attempt = 1; attempt <= 3; attempt++) {
      try {
        const result = await model.generateContent([
          { text: systemPrompt },
          {
            text: `Клиент написал: "${userMessage}"\n\nОтветь коротко (2-4 предложения), живо, как продавец.`,
          },
        ])
        const text = result.response.text()
        console.log(`✅ Success with ${modelName} (attempt ${attempt})`)
        return text
      } catch (err: any) {
        lastError = err
        const status = err?.status ?? 0
        const msg = String(err?.message ?? '')
        const is503 =
          status === 503 ||
          msg.includes('503') ||
          msg.includes('overloaded') ||
          msg.includes('high demand')

        console.log(
          `⚠️ ${modelName} attempt ${attempt}: ${status} - ${msg.substring(0, 100)}`,
        )

        if (is503 && attempt < 3) {
          await new Promise((r) => setTimeout(r, 1000 * attempt))
          continue
        }
        break
      }
    }
  }

  console.error('❌ All Gemini models failed:', lastError?.message)
  return 'Здравствуйте! 👋 Спасибо за сообщение! Менеджер свяжется с вами в ближайшее время.'
}

Deno.serve(async (req) => {
  const url = new URL(req.url)
  console.log(`📨 ${req.method} ${url.pathname}${url.search.substring(0, 100)}`)

  // GET: Webhook Verification
  if (req.method === 'GET') {
    const mode = url.searchParams.get('hub.mode')
    const token = url.searchParams.get('hub.verify_token')
    const challenge = url.searchParams.get('hub.challenge')

    if (mode === 'subscribe' && token === WEBHOOK_VERIFY_TOKEN) {
      console.log('✅ Webhook verified')
      return new Response(challenge, { status: 200 })
    }
    return new Response('Forbidden', { status: 403 })
  }

  // POST: Receive Message
  if (req.method === 'POST') {
    try {
      const body = await req.json()
      console.log('📩 FULL BODY:', JSON.stringify(body))

      for (const entry of body.entry || []) {
        const businessIgId = entry.id
        const events: Array<{
          senderId?: string
          recipientId: string
          messageText?: string
          igMessageId?: string
          isEcho?: boolean
        }> = []

        // Формат 1: Instagram changes[]
        if (entry.changes) {
          for (const change of entry.changes) {
            if (change.field === 'messages') {
              const v = change.value
              events.push({
                senderId: v.sender?.id,
                recipientId: v.recipient?.id ?? businessIgId,
                messageText: v.message?.text,
                igMessageId: v.message?.mid,
                isEcho: v.message?.is_echo === true,
              })
            }
          }
        }

        // Формат 2: messaging[]
        if (entry.messaging) {
          for (const msg of entry.messaging) {
            events.push({
              senderId: msg.sender?.id,
              recipientId: msg.recipient?.id ?? businessIgId,
              messageText: msg.message?.text,
              igMessageId: msg.message?.mid,
              isEcho: msg.message?.is_echo === true,
            })
          }
        }

        console.log(`📊 Parsed ${events.length} events from entry ${businessIgId}`)

        for (const event of events) {
          const { senderId, recipientId, messageText, igMessageId, isEcho } = event

          if (isEcho) {
            console.log('⏭ Skip echo')
            continue
          }
          if (!messageText || !senderId) {
            console.log('⏭ No text/sender')
            continue
          }

          console.log(`💬 From ${senderId} to ${recipientId}: ${messageText}`)

          // 1. Находим бизнес
          const { data: business, error: bizErr } = await supabase
            .from('businesses')
            .select('*')
            .eq('ig_business_id', recipientId)
            .maybeSingle()

          if (bizErr || !business) {
            console.log(`⏭ No business for IG=${recipientId}`, bizErr)
            continue
          }
          if (!business.is_active || !business.auto_reply_enabled) {
            console.log('⏭ Business disabled')
            continue
          }

          console.log(`✅ Business: ${business.display_name}`)

          // 2. Находим/создаём conversation
          const igConvId = `${recipientId}_${senderId}`

          let { data: conversation } = await supabase
            .from('conversations')
            .select('id, is_bot_paused')
            .eq('business_id', business.id)
            .eq('ig_user_id', senderId)
            .maybeSingle()

          if (!conversation) {
            const { data: newConv, error: convErr } = await supabase
              .from('conversations')
              .insert({
                business_id: business.id,
                ig_conversation_id: igConvId,
                ig_user_id: senderId,
                last_message_text: messageText,
                last_message_at: new Date().toISOString(),
                unread_count: 1,
                is_bot_paused: false,
              })
              .select('id, is_bot_paused')
              .single()

            if (convErr) {
              console.error('❌ Failed to create conversation:', convErr)
              continue
            }
            conversation = newConv
            console.log(`💬 Created conversation: ${conversation.id}`)
          } else {
            await supabase
              .from('conversations')
              .update({
                last_message_text: messageText,
                last_message_at: new Date().toISOString(),
                updated_at: new Date().toISOString(),
              })
              .eq('id', conversation.id)
          }

          // Бот на паузе?
          if (conversation.is_bot_paused) {
            console.log('⏸ Bot is paused for this conversation')
            await supabase.from('messages').insert({
              conversation_id: conversation.id,
              role: 'user',
              text: messageText,
              ig_message_id: igMessageId,
              sent_at: new Date().toISOString(),
            })
            continue
          }

          // 3. Сохраняем входящее сообщение
          await supabase.from('messages').insert({
            conversation_id: conversation.id,
            role: 'user',
            text: messageText,
            ig_message_id: igMessageId,
            sent_at: new Date().toISOString(),
          })

          // 4. Промпт
          const { data: promptVersion } = await supabase
            .from('prompt_versions')
            .select('content')
            .eq('business_id', business.id)
            .eq('is_active', true)
            .maybeSingle()

          const systemPrompt =
            promptVersion?.content ?? 'Ты дружелюбный помощник магазина.'

          // 5. Товары
          const { data: products } = await supabase
            .from('products')
            .select('name, description, price_tiyin, stock_qty, category')
            .eq('business_id', business.id)
            .eq('is_active', true)
            .limit(20)

          const productsText =
            (products ?? [])
              .map((p, i) => {
                const priceTenge = Math.floor((p.price_tiyin ?? 0) / 100)
                const priceStr = priceTenge.toLocaleString('ru-RU')
                const stockStr =
                  p.stock_qty && p.stock_qty > 0
                    ? ` (в наличии: ${p.stock_qty})`
                    : ''
                const descStr = p.description ? `: ${p.description}` : ''
                return `${i + 1}. ${p.name} — ${priceStr} ₸${stockStr}${descStr}`
              })
              .join('\n') || 'Пока товары не загружены'

          // 6. История диалога
          const { data: history } = await supabase
            .from('messages')
            .select('role, text')
            .eq('conversation_id', conversation.id)
            .order('sent_at', { ascending: false })
            .limit(6)

          const historyText = (history ?? [])
            .reverse()
            .map((m) => `${m.role === 'user' ? 'Клиент' : 'Бот'}: ${m.text}`)
            .join('\n')

          // 7. Финальный промпт
          const fullPrompt =
            systemPrompt
              .replace(/\{business_name\}/g, business.display_name ?? '')
              .replace(/\{niche\}/g, business.niche ?? '')
              .replace(/\{products\}/g, productsText) +
            (historyText ? `\n\nИстория диалога:\n${historyText}` : '')

          // 8. Gemini
          console.log('🤖 Generating AI reply...')
          const aiReply = await generateWithFallback(fullPrompt, messageText)
          console.log(`✅ AI: ${aiReply.substring(0, 150)}`)

      // 9. Отправка в Instagram (через /me/messages - старый endpoint, работает с pages_messaging)
const sendUrl = `https://graph.facebook.com/v21.0/me/messages?access_token=${encodeURIComponent(business.access_token)}`
const sendRes = await fetch(sendUrl, {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    recipient: { id: senderId },
    message: { text: aiReply },
    messaging_type: 'RESPONSE',
  }),
})

          const sendJson = await sendRes.json()
          console.log(`📤 Sent (${sendRes.status}):`, JSON.stringify(sendJson))

          // 10. Сохраняем ответ бота
          await supabase.from('messages').insert({
            conversation_id: conversation.id,
            role: 'assistant',
            text: aiReply,
            ig_message_id: sendJson.message_id ?? null,
            sent_at: new Date().toISOString(),
            metadata: { send_status: sendRes.status, send_response: sendJson },
          })

          // 11. Обновляем last_message
          await supabase
            .from('conversations')
            .update({
              last_message_text: aiReply,
              last_message_at: new Date().toISOString(),
              updated_at: new Date().toISOString(),
            })
            .eq('id', conversation.id)

          console.log('💾 All saved to DB')
        }
      }

      return new Response('OK', { status: 200 })
    } catch (error) {
      console.error('❌ Handler error:', error)
      return new Response('OK', { status: 200 })
    }
  }

  return new Response('Method not allowed', { status: 405 })
})
